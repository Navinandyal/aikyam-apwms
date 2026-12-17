-- V8: real email invitation lifecycle; non-destructive migration.
begin;
alter table public.org_invites add column if not exists created_at timestamptz not null default now();
alter table public.org_invites add column if not exists delivery_status text not null default 'not_sent' check(delivery_status in ('not_sent','sending','sent','failed'));
alter table public.org_invites add column if not exists sent_at timestamptz;
alter table public.org_invites add column if not exists provider_message_id text;
alter table public.org_invites add column if not exists requires_password boolean not null default false;
create or replace function public.org_invite(o uuid,e text,n text,c text,d jsonb) returns text language plpgsql security definer set search_path='' as $$declare actor text:=public.my_role(o); token text:=gen_random_uuid()::text||gen_random_uuid()::text; i uuid;begin
 if coalesce(actor,'') not in ('Owner','Admin','HR') or c='OW' or public.org_role_base(c) is null or actor<>'Owner' and c='AD' or actor='HR' and c not in ('EMP','DEV','QAE','UX') then raise exception 'Forbidden';end if;
 if e is null or c is null or e !~* '^[^ @]+@[^ @]+\.[^ @]+$' or length(e)>254 or coalesce(length(btrim(n)),0) not between 1 and 150 or jsonb_typeof(d) is distinct from 'object' then raise exception 'Invalid invitation';end if;
 if not public.org_unit_valid(o,nullif(d->>'department','')::uuid,'department') or not public.org_unit_valid(o,nullif(d->>'designation','')::uuid,'designation') then raise exception 'Invalid department/designation';end if;
 e:=lower(btrim(e));
 perform pg_advisory_xact_lock(hashtext(o::text));
 if (select count(*) from public.org_invites where org_id=o and created_by=auth.uid() and created_at>now()-interval '1 hour')>=15 then raise exception 'Invitation limit reached; try again later';end if;
 if exists(select 1 from public.memberships m join auth.users a on a.id=m.user_id where m.org_id=o and lower(a.email)=lower(e)) then raise exception 'Already a member';end if;
 update public.org_invites set revoked_at=now() where org_id=o and lower(email)=lower(e) and accepted_at is null and revoked_at is null;
 insert into public.org_invites(org_id,email,name,role_code,token_hash,created_by,details,requires_password) values(o,lower(btrim(e)),btrim(n),c,encode(sha256(convert_to(token,'UTF8')),'hex'),auth.uid(),d,not exists(select 1 from auth.users where lower(email)=e and coalesce(encrypted_password,'')<>'')) returning id into i;
 perform public.org_audit(o,'INVITE','employees',i,jsonb_build_object('role',c));return token;end$$;
create or replace function public.org_accept_invite(t text) returns uuid language plpgsql security definer set search_path='' as $$declare inv public.org_invites; e text; dep uuid; des uuid;begin
 if auth.uid() is null then raise exception 'Sign in first';end if;
 select lower(email) into e from auth.users where id=auth.uid() and email_confirmed_at is not null;
 select * into inv from public.org_invites where token_hash=encode(sha256(convert_to(t,'UTF8')),'hex') and email=e and expires_at>now() and accepted_at is null and revoked_at is null for update;
 if not found then raise exception 'Invalid, expired, used or mismatched invitation';end if;
 if inv.delivery_status='failed' then raise exception 'Invitation delivery failed; request a new invitation';end if;
 if inv.requires_password and not exists(select 1 from auth.users where id=auth.uid() and coalesce(encrypted_password,'')<>'') then raise exception 'Create your password before accepting this invitation';end if;
 if exists(select 1 from public.memberships where org_id=inv.org_id and user_id=auth.uid()) then raise exception 'Already a member';end if;
 dep:=nullif(inv.details->>'department','')::uuid;des:=nullif(inv.details->>'designation','')::uuid;
 if not public.org_unit_valid(inv.org_id,dep,'department') or not public.org_unit_valid(inv.org_id,des,'designation') then raise exception 'Invitation references archived data; request a new invitation';end if;
 insert into public.memberships(org_id,user_id,name,role,role_code,qa_lead,department_id,designation_id,department,designation) values(inv.org_id,auth.uid(),inv.name,public.org_role_base(inv.role_code),inv.role_code,inv.role_code='QAL',dep,des,coalesce((select name from public.org_units where id=dep),''),coalesce((select name from public.org_units where id=des),''));
 update public.org_invites set accepted_at=now() where id=inv.id;perform public.org_audit(inv.org_id,'ACCEPT_INVITE','employees',auth.uid());return inv.org_id;end$$;

-- A service-role-only context lookup; the browser never receives Auth user metadata or raw provider secrets.
create or replace function public.org_invite_mail_context(t text) returns jsonb language plpgsql security definer set search_path='' as $$
declare inv public.org_invites; company text; existing boolean; needs boolean;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Forbidden';end if;
 select * into inv from public.org_invites where token_hash=encode(sha256(convert_to(t,'UTF8')),'hex') and revoked_at is null and accepted_at is null and expires_at>now() for update;
 if not found or inv.delivery_status<>'not_sent' then raise exception 'Invitation unavailable';end if;
 select name into company from public.organizations where id=inv.org_id;
 select exists(select 1 from auth.users where lower(email)=inv.email), not exists(select 1 from auth.users where lower(email)=inv.email and coalesce(encrypted_password,'')<>'') into existing,needs;
 update public.org_invites set delivery_status='sending',requires_password=needs where id=inv.id;
 return jsonb_build_object('id',inv.id,'email',inv.email,'name',inv.name,'role_code',inv.role_code,'company',company,'existing',existing,'requires_password',needs);
end$$;
create or replace function public.org_invite_delivery(i uuid,s text,m text default null) returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.role() is distinct from 'service_role' or s not in ('sent','failed') then raise exception 'Forbidden';end if;
 update public.org_invites set delivery_status=s,sent_at=case when s='sent' then now() else null end,provider_message_id=case when s='sent' then left(m,200) else null end where id=i and delivery_status='sending';
 if not found then raise exception 'Invitation delivery state unavailable';end if;
 insert into public.audit_log(org_id,actor_id,action,module,record_id,detail) select org_id,created_by,case when s='sent' then 'INVITE_SENT' else 'INVITE_DELIVERY_FAILED' end,'employees',id,jsonb_build_object('status',s) from public.org_invites where id=i;
end$$;
create or replace function public.org_list_invites_v8(o uuid) returns table(id uuid,email text,name text,role_code text,expires_at timestamptz,accepted_at timestamptz,revoked_at timestamptz,delivery_status text,sent_at timestamptz,created_at timestamptz) language sql stable security definer set search_path='' as $$
 select i.id,i.email,i.name,i.role_code,i.expires_at,i.accepted_at,i.revoked_at,i.delivery_status,i.sent_at,i.created_at from public.org_invites i where i.org_id=o and public.my_role(o) in ('Owner','Admin','HR') order by i.created_at desc$$;
create or replace function public.org_invite_preview(t text) returns jsonb language plpgsql stable security definer set search_path='' as $$declare inv public.org_invites; e text;begin
 select lower(email) into e from auth.users where id=auth.uid() and email_confirmed_at is not null;
 select * into inv from public.org_invites where token_hash=encode(sha256(convert_to(t,'UTF8')),'hex') and email=e and expires_at>now() and accepted_at is null and revoked_at is null and delivery_status<>'failed';
 if not found then raise exception 'Invitation is expired, revoked, used, or belongs to another email';end if;
 return jsonb_build_object('company',(select name from public.organizations where id=inv.org_id),'name',inv.name,'email',inv.email,'role_code',inv.role_code,'requires_password',inv.requires_password);
end$$;
revoke all on function public.org_invite_mail_context(text),public.org_invite_delivery(uuid,text,text) from public,anon,authenticated;
grant execute on function public.org_invite_mail_context(text),public.org_invite_delivery(uuid,text,text) to service_role;
revoke all on function public.org_list_invites_v8(uuid),public.org_invite_preview(text) from public,anon;
grant execute on function public.org_list_invites_v8(uuid),public.org_invite_preview(text) to authenticated;
-- A verified invitee must join the intended tenant before bootstrapping an unrelated organization.
create or replace function public.org_invitation_required() returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and exists(select 1 from auth.users a join public.org_invites i on i.email=lower(a.email) where a.id=auth.uid()) and not exists(select 1 from public.memberships m where m.user_id=auth.uid())$$;
revoke all on function public.org_invitation_required() from public,anon;
grant execute on function public.org_invitation_required() to authenticated;
create or replace function public.create_organization(p_name text) returns uuid language plpgsql security definer set search_path='' as $$declare o uuid; begin
 if public.org_invitation_required() then raise exception 'Complete the organization invitation first';end if;
 if auth.uid() is null or exists(select 1 from public.memberships where user_id=auth.uid()) then raise exception 'Only a new authenticated user may create an organization'; end if;
 perform pg_advisory_xact_lock(hashtext(auth.uid()::text));
 if exists(select 1 from public.memberships where user_id=auth.uid()) then raise exception 'Already a member';end if;
 insert into public.organizations(name) values(btrim(p_name)) returning id into o;
 insert into public.memberships(org_id,user_id,name,role) values(o,auth.uid(),coalesce((select nullif(raw_user_meta_data->>'name','') from auth.users where id=auth.uid()),'Organization owner'),'Owner');
 insert into public.audit_log(org_id,actor_id,action,module) values(o,auth.uid(),'CREATE','organization');return o;end$$;

create or replace function public.org_revoke_invite(o uuid,i uuid) returns void language plpgsql security definer set search_path='' as $$begin if coalesce(public.my_role(o),'') not in ('Owner','Admin','HR') then raise exception 'Forbidden';end if;update public.org_invites set revoked_at=now() where org_id=o and id=i and accepted_at is null and (public.my_role(o)='Owner' or role_code<>'AD') and (public.my_role(o)<>'HR' or role_code in ('EMP','DEV','QAE','UX'));if not found then raise exception 'Invitation unavailable';end if;perform public.org_audit(o,'REVOKE_INVITE','employees',i);end$$;
create or replace function public.can_write(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare ro text:=public.my_role(r.org_id); perm text; ar text; p uuid; begin
 if ro is null or ro in ('Client','Auditor') then return false; end if;
 select area into ar from public.module_config where module=r.module; perm:=public.my_permission(r.org_id,ar);
 p:=case when r.module='projects' then r.id else r.project_id end;
 if r.module='projects' then return ro in ('Owner','Admin','PM') or (ro='Lead' and public.project_access(r.org_id,p)); end if;
 if r.module in ('daily','time') then return r.owner_id=auth.uid() and (p is null or public.project_access(r.org_id,p)); end if;
 if r.module='leave' then return r.owner_id=auth.uid() and perm in ('O','M','C'); end if;
 if r.module='performance' then return (ro='HR' or (r.owner_id=auth.uid() and perm='O')) and not (ro='HR' and r.owner_id=auth.uid()); end if;
 if p is not null and not public.project_access(r.org_id,p) then return false; end if;
 if r.module='sprints' then return p is not null and public.project_access(r.org_id,p) and (ro in ('Owner','Admin','PM') or exists(select 1 from public.memberships where org_id=r.org_id and user_id=auth.uid() and role_code='SM' and active));end if;
 if perm in ('M','MA') then return true; end if;
 if perm in ('E','EA') then return ro='Lead' or r.owner_id=auth.uid() or r.created_by=auth.uid() or (ro='QA' and r.module in ('bugs','testing')); end if;
 return false; end$$;



commit;

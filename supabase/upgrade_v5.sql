-- APWMS Studio: additive migration. Apply once, after V4. No remote deployment.
begin;
alter table public.records add column if not exists display_number bigint generated always as identity;
create unique index if not exists apwms_record_display_number on public.records(display_number);
update public.module_config set fields=fields||jsonb_build_array(
 jsonb_build_object('key','area','label','Area path','type','text','options','[]'::jsonb,'required',false),
 jsonb_build_object('key','points','label','Story points','type','number','options','[]'::jsonb,'required',false),
 jsonb_build_object('key','remaining','label','Remaining work (minutes)','type','number','options','[]'::jsonb,'required',false),
 jsonb_build_object('key','tags','label','Tags (comma separated)','type','text','options','[]'::jsonb,'required',false)
) where module='tasks' and not exists(select 1 from jsonb_array_elements(fields) f where f->>'key'='points');
create table if not exists public.saved_work_queries (
 id uuid primary key default gen_random_uuid(),org_id uuid not null,user_id uuid not null default auth.uid(),
 name text not null check(length(btrim(name)) between 1 and 80), filters jsonb not null,
 created_at timestamptz not null default now(),
 foreign key(org_id,user_id) references public.memberships(org_id,user_id),unique(org_id,user_id,name),
 check(jsonb_typeof(filters)='object' and octet_length(filters::text)<4096),
 check(filters - array['text','status','type','priority','owner','project','sprint','area','mine'] = '{}'::jsonb)
);
alter table public.saved_work_queries enable row level security;
drop policy if exists queries_read on public.saved_work_queries;
create policy queries_read on public.saved_work_queries for select to authenticated using (user_id=auth.uid() and public.my_role(org_id) is not null and public.my_permission(org_id,'tasks')<>'-');
drop policy if exists queries_create on public.saved_work_queries;
create policy queries_create on public.saved_work_queries for insert to authenticated with check (user_id=auth.uid() and public.my_role(org_id) is not null and public.my_permission(org_id,'tasks')<>'-');
drop policy if exists queries_delete on public.saved_work_queries;
create policy queries_delete on public.saved_work_queries for delete to authenticated using (user_id=auth.uid() and public.my_role(org_id) is not null and public.my_permission(org_id,'tasks')<>'-');
revoke all on public.saved_work_queries from anon,authenticated;
grant select,insert,delete on public.saved_work_queries to authenticated;

create or replace function public.can_read(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare role_name text:=public.my_role(r.org_id); perm text; ar text; p uuid;
begin
 if role_name is null then return false; end if;
 select area into ar from public.module_config where module=r.module; perm:=public.my_permission(r.org_id,ar);
 if perm='-' then return false; end if;
 p:=case when r.module='projects' then r.id else r.project_id end;
 if role_name='Client' then return perm='S' and r.shared and public.project_access(r.org_id,p) and (r.module='projects' or exists(select 1 from public.records pr where pr.id=p and pr.org_id=r.org_id and pr.shared)); end if;
 if r.module='performance' then return r.owner_id=auth.uid() or role_name='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module='leave' then return r.owner_id=auth.uid() or role_name='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module in ('daily','time') then return r.owner_id=auth.uid() or role_name in ('Owner','Admin') or (role_name not in ('Client','Auditor') and public.is_manager(r.org_id,r.owner_id)) or (role_name='PM' and p is not null and public.project_access(r.org_id,p)); end if;
 if perm='C' then return role_name='Lead' and r.module='release' and public.project_access(r.org_id,p) or role_name='QA' and r.module='release' and public.project_access(r.org_id,p); end if;
 if perm='O' then return r.owner_id=auth.uid(); end if;
 return p is null or public.project_access(r.org_id,p);
end$$;

create or replace function public.can_approve(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare ro text:=public.my_role(r.org_id); begin
 if ro is null or r.owner_id=auth.uid() or r.created_by=auth.uid() or not public.can_read(r) then return false; end if;
 if r.module in ('daily','time') then return ro not in ('Client','Auditor') and public.is_manager(r.org_id,r.owner_id); end if;
 if r.module in ('leave','performance') then return ro='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module='release' then return ro in ('Owner','Admin','PM'); end if;
 if r.module in ('phases','requirements','documents','reviews') then return ro in ('Owner','Admin','PM','Lead'); end if;
 return false; end$$;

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
 if r.module='sprints' and p is not null and exists(select 1 from public.memberships where org_id=r.org_id and user_id=auth.uid() and role_code='SM' and active) then return true;end if;
 if perm in ('M','MA') then return true; end if;
 if perm in ('E','EA') then return ro='Lead' or r.owner_id=auth.uid() or r.created_by=auth.uid() or (ro='QA' and r.module in ('bugs','testing')); end if;
 return false; end$$;


-- Demo expansion can only operate on a newly provisioned, marked synthetic workspace.
create or replace function public.apwms_seed_studio_demo(o uuid) returns void language plpgsql security definer set search_path='' as $$
declare p uuid; sp uuid; own uuid; pm uuid; dev uuid; qa uuid; ux uuid; lead uuid; ep uuid; feat uuid; story uuid;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Service role required';end if;
 perform pg_advisory_xact_lock(hashtext(o::text));
 if not exists(select 1 from public.organizations where id=o and plan='Demo only' and slug='demo-'||replace(o::text,'-','')) or not exists(select 1 from public.audit_log where org_id=o and action='DEMO_SEED') then raise exception 'Not a provisioned demo organization';end if;
 if exists(select 1 from public.audit_log where org_id=o and action='STUDIO_DEMO_SEED') then return;end if;
 select user_id into own from public.memberships where org_id=o and role_code='OW';
 select user_id into pm from public.memberships where org_id=o and role_code='PM';
 select user_id into dev from public.memberships where org_id=o and role_code='DEV';
 select user_id into qa from public.memberships where org_id=o and role_code='QAE';
 select user_id into ux from public.memberships where org_id=o and role_code='UX';
 select user_id into lead from public.memberships where org_id=o and role_code='TL';
 select id into p from public.records where org_id=o and module='projects' and data->>'key'='DEMO';
 select id into sp from public.records where org_id=o and module='sprints' and project_id=p and title='Demo sprint';
 if p is null or sp is null or own is null or dev is null or qa is null or ux is null or pm is null or lead is null then raise exception 'Missing demo baseline';end if;
 update public.records set data=data||'{"capacity":2400}'::jsonb where org_id=o and id=sp;
 insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'tasks',p,pm,own,'Customer experience','In Progress','{"type":"Epic","priority":"High","area":"Product"}') returning id into ep;
 insert into public.records(org_id,module,project_id,parent_id,owner_id,created_by,title,status,data) values(o,'tasks',p,ep,pm,own,'Customer onboarding','In Progress','{"type":"Feature","priority":"High","area":"Product/Onboarding"}') returning id into feat;
 insert into public.records(org_id,module,project_id,parent_id,sprint_id,owner_id,created_by,title,status,data) values(o,'tasks',p,feat,sp,dev,own,'As a customer, I can create my account','In Progress','{"type":"Story","priority":"High","points":5,"area":"Product/Onboarding","description":"Validate required registration fields and show useful errors."}') returning id into story;
 insert into public.records(org_id,module,project_id,parent_id,sprint_id,owner_id,created_by,title,status,data) values
 (o,'tasks',p,story,sp,ux,own,'Design the registration journey','Done','{"type":"Task","priority":"Medium","estimate":180,"remaining":0,"area":"Design","tags":"UX, onboarding"}'),
 (o,'tasks',p,story,sp,dev,own,'Build registration API','In Progress','{"type":"Task","priority":"High","estimate":360,"remaining":180,"area":"Engineering","tags":"API, auth"}'),
 (o,'tasks',p,story,sp,qa,own,'Verify invalid registration inputs','To Do','{"type":"Task","priority":"Medium","estimate":120,"remaining":120,"area":"Quality","tags":"regression"}'),
 (o,'tasks',p,story,sp,lead,own,'Review account data privacy requirements','Blocked','{"type":"Task","priority":"High","estimate":90,"remaining":90,"area":"Engineering","description":"Awaiting a confirmed retention policy."}');
 insert into public.records(org_id,module,project_id,sprint_id,owner_id,created_by,title,status,data) values(o,'bugs',p,sp,dev,qa,'Registration accepts an invalid email','Assigned','{"severity":"Major","priority":"High","environment":"QA","repro":"Enter an invalid email and submit the registration form.","expected":"Validation error","actual":"Form accepted","area":"Product/Onboarding"}');
 insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'daily',p,dev,dev,'Demo daily update','Submitted',jsonb_build_object('date',current_date::text,'minutes',180,'description','Implemented registration validation.','plan','Complete integration checks.'));
 insert into public.audit_log(org_id,actor_id,action,module,detail) values(o,own,'STUDIO_DEMO_SEED','organization','{"synthetic":true}');
end$$;
revoke all on function public.apwms_seed_studio_demo(uuid) from public,anon,authenticated;
grant execute on function public.apwms_seed_studio_demo(uuid) to service_role;
commit;

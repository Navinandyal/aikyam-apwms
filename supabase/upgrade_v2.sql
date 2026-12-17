-- Run on the existing APWMS database AFTER schema.sql was installed once.
-- Non-destructive and safe to rerun. No data or existing accounts are removed.
begin;
-- Comments are separate, tenant-scoped records. Existing business records are unchanged.
create table if not exists public.record_comments(
 id uuid primary key default gen_random_uuid(), org_id uuid not null, record_id uuid not null,
 author_id uuid not null, body text not null check(length(btrim(body)) between 1 and 4000),
 created_at timestamptz not null default now(),
 foreign key(org_id,record_id) references public.records(org_id,id) on delete cascade,
 foreign key(org_id,author_id) references public.memberships(org_id,user_id)
);
create index if not exists record_comments_scope on public.record_comments(org_id,record_id,created_at);
alter table public.record_comments enable row level security;
revoke all on public.record_comments from public,anon,authenticated;
grant select on public.record_comments to authenticated;
drop policy if exists comments_read on public.record_comments;
create policy comments_read on public.record_comments for select to authenticated using(
 public.my_role(org_id) not in ('Client','Auditor') and exists(
 select 1 from public.records r where r.org_id=record_comments.org_id and r.id=record_comments.record_id
 and r.module in ('projects','tasks','bugs','testing','development','requirements','reviews') and public.can_read(r)));
create or replace function public.add_record_comment(p_org uuid,p_record uuid,p_body text) returns uuid
language plpgsql security definer set search_path='' as $$
declare r public.records; c uuid; ro text:=public.my_role(p_org);
begin
 if ro is null or ro in ('Client','Auditor') then raise exception 'Comment access forbidden';end if;
 if p_body is null or length(btrim(p_body)) not between 1 and 4000 then raise exception 'Comment must contain 1–4000 characters';end if;
 select * into r from public.records where org_id=p_org and id=p_record;
 if not found or r.module not in ('projects','tasks','bugs','testing','development','requirements','reviews') or not public.can_read(r) then raise exception 'Record not found or forbidden';end if;
 insert into public.record_comments(org_id,record_id,author_id,body) values(p_org,p_record,auth.uid(),btrim(p_body)) returning id into c;
 insert into public.audit_log(org_id,actor_id,action,module,record_id,project_id,detail) values(p_org,auth.uid(),'COMMENT',r.module,r.id,case when r.module='projects' then r.id else r.project_id end,jsonb_build_object('comment_id',c));
 if r.owner_id<>auth.uid() then insert into public.notifications(org_id,user_id,record_id,message) values(p_org,r.owner_id,r.id,'A new comment was added to your work record');end if;
 return c;
end $$;
revoke all on function public.add_record_comment(uuid,uuid,text) from public,anon;
grant execute on function public.add_record_comment(uuid,uuid,text) to authenticated;
do $$
declare t text;
begin
 if not exists(select 1 from pg_publication where pubname='supabase_realtime') then
  raise exception 'Supabase Realtime publication missing. Enable Realtime in your Supabase project first.';
 end if;
 foreach t in array array['records','memberships','project_members','notifications','audit_log','record_comments'] loop
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
   execute format('alter publication supabase_realtime add table public.%I',t);
  end if;
 end loop;
end $$;
commit;

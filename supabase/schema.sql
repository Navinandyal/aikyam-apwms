-- Run once in a NEW Supabase project. All business writes use guarded RPCs.
begin;
create table public.organizations(id uuid primary key default gen_random_uuid(), name text not null check(length(name) between 1 and 150), timezone text not null default 'Asia/Kolkata', created_at timestamptz not null default now());
create table public.memberships(org_id uuid references public.organizations on delete cascade,user_id uuid references auth.users on delete cascade, name text not null, role text not null check(role in ('Owner','Admin','HR','PM','Lead','Dev','QA','Employee','Client','Auditor')), department text not null default '', designation text not null default '', manager_id uuid, qa_lead boolean not null default false, active boolean not null default true, primary key(org_id,user_id), foreign key(org_id,manager_id) references public.memberships(org_id,user_id),check(manager_id is distinct from user_id),check(not qa_lead or role='QA'));
create table public.permission_matrix(area text not null,role text not null,permission text not null, primary key(area,role));
create table public.module_config(module text primary key,area text not null,project_required boolean not null,statuses text[] not null,fields jsonb not null);
create table public.records(id uuid primary key default gen_random_uuid(),org_id uuid not null references public.organizations on delete cascade,module text not null references public.module_config(module), project_id uuid, parent_id uuid, sprint_id uuid, owner_id uuid not null, created_by uuid not null, title text not null check(length(btrim(title)) between 1 and 240),status text not null, data jsonb not null default '{}',shared boolean not null default false,version int not null default 1,created_at timestamptz not null default now(),updated_at timestamptz not null default now(),unique(org_id,id),foreign key(org_id,project_id) references public.records(org_id,id),foreign key(org_id,parent_id) references public.records(org_id,id),foreign key(org_id,sprint_id) references public.records(org_id,id),foreign key(org_id,owner_id) references public.memberships(org_id,user_id),foreign key(org_id,created_by) references public.memberships(org_id,user_id),check(jsonb_typeof(data)='object'));
create unique index unique_project_key on public.records(org_id,lower(data->>'key')) where module='projects';
create index records_scope on public.records(org_id,module,project_id); create index records_owner on public.records(org_id,owner_id); 
create table public.project_members(org_id uuid not null, project_id uuid not null,user_id uuid not null,primary key(org_id,project_id,user_id),foreign key(org_id,project_id) references public.records(org_id,id) on delete cascade,foreign key(org_id,user_id) references public.memberships(org_id,user_id) on delete cascade);
create table public.audit_log(id bigint generated always as identity primary key,org_id uuid not null references public.organizations,actor_id uuid not null,action text not null,module text not null,record_id uuid,project_id uuid,created_at timestamptz not null default now(),detail jsonb not null default '{}');
create table public.notifications(id uuid primary key default gen_random_uuid(),org_id uuid not null,user_id uuid not null,record_id uuid,message text not null,read_at timestamptz,created_at timestamptz not null default now(),foreign key(org_id,user_id) references public.memberships(org_id,user_id));
insert into public.permission_matrix values ('organization','Owner','M'),
('organization','Admin','M'),
('organization','HR','V'),
('organization','PM','-'),
('organization','Lead','-'),
('organization','Dev','-'),
('organization','QA','-'),
('organization','Employee','-'),
('organization','Client','-'),
('organization','Auditor','V'),
('employees','Owner','M'),
('employees','Admin','M'),
('employees','HR','M'),
('employees','PM','V'),
('employees','Lead','E'),
('employees','Dev','O'),
('employees','QA','O'),
('employees','Employee','O'),
('employees','Client','-'),
('employees','Auditor','V'),
('projects','Owner','M'),
('projects','Admin','M'),
('projects','HR','V'),
('projects','PM','M'),
('projects','Lead','E'),
('projects','Dev','V'),
('projects','QA','V'),
('projects','Employee','V'),
('projects','Client','S'),
('projects','Auditor','V'),
('tasks','Owner','M'),
('tasks','Admin','M'),
('tasks','HR','-'),
('tasks','PM','M'),
('tasks','Lead','E'),
('tasks','Dev','E'),
('tasks','QA','E'),
('tasks','Employee','E'),
('tasks','Client','S'),
('tasks','Auditor','V'),
('sprints','Owner','M'),
('sprints','Admin','M'),
('sprints','HR','-'),
('sprints','PM','M'),
('sprints','Lead','E'),
('sprints','Dev','E'),
('sprints','QA','V'),
('sprints','Employee','E'),
('sprints','Client','S'),
('sprints','Auditor','V'),
('daily','Owner','V'),
('daily','Admin','V'),
('daily','HR','C'),
('daily','PM','C'),
('daily','Lead','A'),
('daily','Dev','O'),
('daily','QA','O'),
('daily','Employee','O'),
('daily','Client','-'),
('daily','Auditor','C'),
('time','Owner','V'),
('time','Admin','V'),
('time','HR','C'),
('time','PM','C'),
('time','Lead','A'),
('time','Dev','O'),
('time','QA','O'),
('time','Employee','O'),
('time','Client','-'),
('time','Auditor','C'),
('leave','Owner','C'),
('leave','Admin','C'),
('leave','HR','M'),
('leave','PM','O'),
('leave','Lead','C'),
('leave','Dev','O'),
('leave','QA','O'),
('leave','Employee','O'),
('leave','Client','-'),
('leave','Auditor','C'),
('development','Owner','M'),
('development','Admin','M'),
('development','HR','-'),
('development','PM','M'),
('development','Lead','E'),
('development','Dev','E'),
('development','QA','V'),
('development','Employee','-'),
('development','Client','-'),
('development','Auditor','V'),
('testing','Owner','M'),
('testing','Admin','M'),
('testing','HR','-'),
('testing','PM','M'),
('testing','Lead','E'),
('testing','Dev','E'),
('testing','QA','EA'),
('testing','Employee','-'),
('testing','Client','S'),
('testing','Auditor','V'),
('release','Owner','A'),
('release','Admin','A'),
('release','HR','-'),
('release','PM','MA'),
('release','Lead','C'),
('release','Dev','E'),
('release','QA','C'),
('release','Employee','-'),
('release','Client','S'),
('release','Auditor','V'),
('documents','Owner','M'),
('documents','Admin','M'),
('documents','HR','C'),
('documents','PM','M'),
('documents','Lead','E'),
('documents','Dev','E'),
('documents','QA','E'),
('documents','Employee','E'),
('documents','Client','S'),
('documents','Auditor','C'),
('performance','Owner','C'),
('performance','Admin','C'),
('performance','HR','M'),
('performance','PM','C'),
('performance','Lead','C'),
('performance','Dev','O'),
('performance','QA','O'),
('performance','Employee','O'),
('performance','Client','-'),
('performance','Auditor','-'),
('reports','Owner','M'),
('reports','Admin','M'),
('reports','HR','C'),
('reports','PM','V'),
('reports','Lead','V'),
('reports','Dev','O'),
('reports','QA','V'),
('reports','Employee','O'),
('reports','Client','S'),
('reports','Auditor','V'),
('audit','Owner','V'),
('audit','Admin','V'),
('audit','HR','C'),
('audit','PM','C'),
('audit','Lead','-'),
('audit','Dev','-'),
('audit','QA','-'),
('audit','Employee','-'),
('audit','Client','-'),
('audit','Auditor','V'),
('settings','Owner','M'),
('settings','Admin','M'),
('settings','HR','C'),
('settings','PM','C'),
('settings','Lead','-'),
('settings','Dev','-'),
('settings','QA','-'),
('settings','Employee','-'),
('settings','Client','-'),
('settings','Auditor','V');
insert into public.module_config values ('projects','projects',false,array['Planning','Active','On Hold','Completed','Cancelled'],'[{"key":"key","label":"Project key","type":"text","options":[],"required":true},{"key":"methodology","label":"Methodology","type":"select","options":["Agile","Waterfall","Hybrid"],"required":false},{"key":"start","label":"Start date","type":"date","options":[],"required":false},{"key":"due","label":"Target end date","type":"date","options":[],"required":false},{"key":"scope","label":"Scope / objectives","type":"textarea","options":[],"required":false},{"key":"risks","label":"Risks / dependencies","type":"textarea","options":[],"required":false}]'::jsonb),
('phases','projects',true,array['Not Started','In Progress','Submitted','Approved','Rejected'],'[{"key":"weight","label":"Phase weight (%)","type":"number","options":[],"required":false},{"key":"progress","label":"Completion (%)","type":"number","options":[],"required":false},{"key":"start","label":"Planned start","type":"date","options":[],"required":false},{"key":"due","label":"Planned end","type":"date","options":[],"required":false},{"key":"gate","label":"Gate criteria","type":"textarea","options":[],"required":false}]'::jsonb),
('requirements','tasks',true,array['Draft','Submitted','Clarification Requested','Rejected','Approved'],'[{"key":"type","label":"Requirement type","type":"select","options":["Functional","Non-functional"],"required":false},{"key":"priority","label":"Priority","type":"select","options":["Must","Should","Could"],"required":false},{"key":"criteria","label":"Acceptance criteria","type":"textarea","options":[],"required":false},{"key":"description","label":"Description","type":"textarea","options":[],"required":false}]'::jsonb),
('tasks','tasks',true,array['New','To Do','In Progress','In Review','Blocked','Done','Cancelled'],'[{"key":"type","label":"Work item type","type":"select","options":["Initiative","Epic","Feature","Story","Task","Subtask","Requirement","Change Request","Technical Debt","Research","Improvement","Risk","Issue","Milestone"],"required":false},{"key":"priority","label":"Priority","type":"select","options":["Low","Medium","High","Critical"],"required":false},{"key":"due","label":"Due date","type":"date","options":[],"required":false},{"key":"estimate","label":"Estimated minutes","type":"number","options":[],"required":false},{"key":"progress","label":"Completion (%)","type":"number","options":[],"required":false},{"key":"description","label":"Description / acceptance criteria","type":"textarea","options":[],"required":false}]'::jsonb),
('sprints','sprints',true,array['Planning','Active','Completed','Cancelled'],'[{"key":"start","label":"Start date","type":"date","options":[],"required":false},{"key":"due","label":"End date","type":"date","options":[],"required":false},{"key":"capacity","label":"Capacity (minutes)","type":"number","options":[],"required":false},{"key":"goal","label":"Sprint goal","type":"textarea","options":[],"required":false}]'::jsonb),
('daily','daily',true,array['Draft','Submitted','Clarification Requested','Rejected','Approved'],'[{"key":"date","label":"Work date","type":"date","options":[],"required":false},{"key":"minutes","label":"Actual minutes","type":"number","options":[],"required":false},{"key":"estimate","label":"Estimated minutes","type":"number","options":[],"required":false},{"key":"progress","label":"Completion (%)","type":"number","options":[],"required":false},{"key":"description","label":"Work completed","type":"textarea","options":[],"required":false},{"key":"blocker","label":"Blockers","type":"textarea","options":[],"required":false},{"key":"plan","label":"Tomorrow’s plan","type":"textarea","options":[],"required":false}]'::jsonb),
('time','time',false,array['Draft','Submitted','Clarification Requested','Rejected','Approved'],'[{"key":"type","label":"Record type","type":"select","options":["Timesheet","Attendance"],"required":false},{"key":"date","label":"Work date","type":"date","options":[],"required":false},{"key":"minutes","label":"Logged minutes","type":"number","options":[],"required":false},{"key":"checkin","label":"Check-in","type":"time","options":[],"required":false},{"key":"checkout","label":"Check-out","type":"time","options":[],"required":false},{"key":"attendance","label":"Attendance","type":"select","options":["Present","Absent","On Leave","Half Day"],"required":false},{"key":"description","label":"Notes","type":"textarea","options":[],"required":false}]'::jsonb),
('leave','leave',false,array['Draft','Submitted','Clarification Requested','Rejected','Approved'],'[{"key":"type","label":"Leave type","type":"select","options":["Casual","Sick","Earned","Unpaid","Compensatory"],"required":false},{"key":"start","label":"From","type":"date","options":[],"required":false},{"key":"due","label":"To","type":"date","options":[],"required":false},{"key":"half","label":"Day type","type":"select","options":["Full day","First half","Second half"],"required":false},{"key":"reason","label":"Private reason","type":"textarea","options":[],"required":false}]'::jsonb),
('development','development',true,array['New','To Do','In Progress','In Review','Blocked','Done','Cancelled'],'[{"key":"discipline","label":"Discipline","type":"select","options":["Frontend","Backend","API","Database","DevOps","Mobile"],"required":false},{"key":"branch","label":"Repository / branch","type":"text","options":[],"required":false},{"key":"url","label":"Commit or PR URL","type":"url","options":[],"required":false},{"key":"description","label":"Development notes","type":"textarea","options":[],"required":false}]'::jsonb),
('reviews','development',true,array['Draft','Submitted','Changes Requested','Approved','Rejected'],'[{"key":"url","label":"Pull request URL","type":"url","options":[],"required":false},{"key":"repository","label":"Repository","type":"text","options":[],"required":false},{"key":"description","label":"Review notes","type":"textarea","options":[],"required":false}]'::jsonb),
('testing','testing',true,array['Not Executed','In Progress','Passed','Failed','Blocked','Skipped'],'[{"key":"plan","label":"Test plan","type":"text","options":[],"required":false},{"key":"type","label":"Test type","type":"select","options":["Functional","Regression","API","Negative","Performance","Security"],"required":false},{"key":"environment","label":"Environment","type":"select","options":["Development","QA","Staging","Production"],"required":false},{"key":"preconditions","label":"Preconditions","type":"textarea","options":[],"required":false},{"key":"steps","label":"Test steps","type":"textarea","options":[],"required":false},{"key":"expected","label":"Expected result","type":"textarea","options":[],"required":false},{"key":"actual","label":"Actual result","type":"textarea","options":[],"required":false}]'::jsonb),
('bugs','testing',true,array['New','Assigned','In Progress','Fixed','Ready for Retest','Retested','Closed','Reopened','Rejected','Duplicate','Deferred'],'[{"key":"severity","label":"Severity","type":"select","options":["Trivial","Minor","Major","Critical","Blocker"],"required":false},{"key":"priority","label":"Priority","type":"select","options":["Low","Medium","High","Critical"],"required":false},{"key":"environment","label":"Environment","type":"select","options":["Development","QA","Staging","Production"],"required":false},{"key":"area","label":"Area path","type":"text","options":[],"required":false},{"key":"repro","label":"Reproduction steps","type":"textarea","options":[],"required":false},{"key":"expected","label":"Expected result","type":"textarea","options":[],"required":false},{"key":"actual","label":"Actual result","type":"textarea","options":[],"required":false},{"key":"system","label":"System information","type":"textarea","options":[],"required":false},{"key":"build","label":"Found in build","type":"text","options":[],"required":false},{"key":"integratedBuild","label":"Fixed in build","type":"text","options":[],"required":false},{"key":"evidence","label":"Evidence URL","type":"url","options":[],"required":false},{"key":"resolution","label":"Resolution / retest evidence","type":"textarea","options":[],"required":false}]'::jsonb),
('release','release',true,array['Draft','Submitted','Approved','Rejected','Deployed','Failed','Rolled Back'],'[{"key":"environment","label":"Environment","type":"select","options":["Development","QA","Staging","Production"],"required":false},{"key":"due","label":"Planned date","type":"date","options":[],"required":false},{"key":"gate","label":"Gate criteria / QA evidence","type":"textarea","options":[],"required":false},{"key":"rollback","label":"Rollback plan","type":"textarea","options":[],"required":false},{"key":"verification","label":"Deployment verification","type":"textarea","options":[],"required":false}]'::jsonb),
('documents','documents',true,array['Draft','Submitted','Clarification Requested','Rejected','Approved'],'[{"key":"category","label":"Category","type":"select","options":["Requirements","Design","Architecture","QA","Release","Other"],"required":false},{"key":"version","label":"Version","type":"text","options":[],"required":false},{"key":"url","label":"Private external document link","type":"url","options":[],"required":false},{"key":"description","label":"Description","type":"textarea","options":[],"required":false}]'::jsonb),
('collaboration','documents',true,array['Open','Closed'],'[{"key":"type","label":"Type","type":"select","options":["Discussion","Announcement"],"required":false},{"key":"message","label":"Message","type":"textarea","options":[],"required":false}]'::jsonb),
('performance','performance',false,array['Draft','Submitted','Clarification Requested','Rejected','Approved'],'[{"key":"cycle","label":"Review cycle","type":"text","options":[],"required":false},{"key":"goal","label":"Goals","type":"textarea","options":[],"required":false},{"key":"assessment","label":"Self-assessment","type":"textarea","options":[],"required":false},{"key":"feedback","label":"Human reviewer feedback","type":"textarea","options":[],"required":false},{"key":"rating","label":"Human rating (1–5)","type":"number","options":[],"required":false}]'::jsonb);
create function public.my_role(o uuid) returns text language sql stable security definer set search_path='' as $$select role from public.memberships where org_id=o and user_id=auth.uid() and active$$;
create function public.my_permission(o uuid,a text) returns text language sql stable security definer set search_path='' as $$select coalesce((select permission from public.permission_matrix where area=a and role=public.my_role(o)),'-')$$;
create function public.is_manager(o uuid,u uuid) returns boolean language sql stable security definer set search_path='' as $$select exists(select 1 from public.memberships where org_id=o and user_id=u and manager_id=auth.uid() and active) and public.my_role(o) is not null$$;
create function public.project_access(o uuid,p uuid) returns boolean language sql stable security definer set search_path='' as $$select public.my_role(o) in ('Owner','Admin','HR','Auditor') or exists(select 1 from public.project_members where org_id=o and project_id=p and user_id=auth.uid())$$;
create function public.can_read(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare role_name text:=public.my_role(r.org_id); perm text; ar text; p uuid;
begin
 if role_name is null then return false; end if;
 select area into ar from public.module_config where module=r.module; perm:=public.my_permission(r.org_id,ar);
 if perm='-' then return false; end if;
 p:=case when r.module='projects' then r.id else r.project_id end;
 if role_name='Client' then return perm='S' and r.shared and public.project_access(r.org_id,p) and (r.module='projects' or exists(select 1 from public.records pr where pr.id=p and pr.org_id=r.org_id and pr.shared)); end if;
 if r.module='performance' then return r.owner_id=auth.uid() or role_name='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module='leave' then return r.owner_id=auth.uid() or role_name='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module in ('daily','time') then return r.owner_id=auth.uid() or role_name in ('Owner','Admin') or (role_name='Lead' and public.is_manager(r.org_id,r.owner_id)) or (role_name='PM' and p is not null and public.project_access(r.org_id,p)); end if;
 if perm='C' then return role_name='Lead' and r.module='release' and public.project_access(r.org_id,p) or role_name='QA' and r.module='release' and public.project_access(r.org_id,p); end if;
 if perm='O' then return r.owner_id=auth.uid(); end if;
 return p is null or public.project_access(r.org_id,p);
end$$;
create function public.can_approve(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare ro text:=public.my_role(r.org_id); begin
 if ro is null or r.owner_id=auth.uid() or r.created_by=auth.uid() or not public.can_read(r) then return false; end if;
 if r.module in ('daily','time') then return ro='Lead' and public.is_manager(r.org_id,r.owner_id); end if;
 if r.module in ('leave','performance') then return ro='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module='release' then return ro in ('Owner','Admin','PM'); end if;
 if r.module in ('phases','requirements','documents','reviews') then return ro in ('Owner','Admin','PM','Lead'); end if;
 return false; end$$;
create function public.can_write(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare ro text:=public.my_role(r.org_id); perm text; ar text; p uuid; begin
 if ro is null or ro in ('Client','Auditor') then return false; end if;
 select area into ar from public.module_config where module=r.module; perm:=public.my_permission(r.org_id,ar);
 p:=case when r.module='projects' then r.id else r.project_id end;
 if r.module='projects' then return ro in ('Owner','Admin','PM') or (ro='Lead' and public.project_access(r.org_id,p)); end if;
 if r.module in ('daily','time') then return perm='O' and r.owner_id=auth.uid() and (p is null or public.project_access(r.org_id,p)); end if;
 if r.module='leave' then return r.owner_id=auth.uid() and perm in ('O','M','C'); end if;
 if r.module='performance' then return (ro='HR' or (r.owner_id=auth.uid() and perm='O')) and not (ro='HR' and r.owner_id=auth.uid()); end if;
 if p is not null and not public.project_access(r.org_id,p) then return false; end if;
 if perm in ('M','MA') then return true; end if;
 if perm in ('E','EA') then return ro='Lead' or r.owner_id=auth.uid() or r.created_by=auth.uid() or (ro='QA' and r.module in ('bugs','testing')); end if;
 return false; end$$;
-- RLS applies to every exposed relation; no browser service key is needed.
alter table public.organizations enable row level security;
alter table public.memberships enable row level security;
alter table public.permission_matrix enable row level security;
alter table public.module_config enable row level security;
alter table public.records enable row level security;
alter table public.project_members enable row level security;
alter table public.audit_log enable row level security;
alter table public.notifications enable row level security;
create policy org_read on public.organizations for select to authenticated using(public.my_role(id) is not null);
create policy member_read on public.memberships for select to authenticated using(public.my_role(org_id) is not null and (user_id=auth.uid() or public.my_role(org_id) not in ('Client','Auditor') or public.my_role(org_id)='Auditor'));
create policy matrix_read on public.permission_matrix for select to authenticated using(true);
create policy config_read on public.module_config for select to authenticated using(true);
create policy record_read on public.records for select to authenticated using(public.can_read(records));
create policy pm_read on public.project_members for select to authenticated using(public.my_role(org_id) is not null and (user_id=auth.uid() or (public.my_role(org_id) not in ('Client') and public.project_access(org_id,project_id))));
create policy audit_read on public.audit_log for select to authenticated using(public.my_role(org_id) in ('Owner','Admin','Auditor') or (public.my_role(org_id)='PM' and project_id is not null and public.project_access(org_id,project_id) and module not in ('daily','time','leave','performance')));
create policy notif_read on public.notifications for select to authenticated using(user_id=auth.uid() and public.my_role(org_id) is not null);
revoke all on public.organizations,public.memberships,public.permission_matrix,public.module_config,public.records,public.project_members,public.audit_log,public.notifications from anon,authenticated;
grant select on public.organizations,public.memberships,public.permission_matrix,public.module_config,public.records,public.project_members,public.audit_log,public.notifications to authenticated;
create function public.create_organization(p_name text) returns uuid language plpgsql security definer set search_path='' as $$declare o uuid; begin
 if auth.uid() is null or exists(select 1 from public.memberships where user_id=auth.uid()) then raise exception 'Only a new authenticated user may create an organization'; end if;
 perform pg_advisory_xact_lock(hashtext(auth.uid()::text));
 if exists(select 1 from public.memberships where user_id=auth.uid()) then raise exception 'Already a member';end if;
 insert into public.organizations(name) values(btrim(p_name)) returning id into o;
 insert into public.memberships(org_id,user_id,name,role) values(o,auth.uid(),coalesce((select nullif(raw_user_meta_data->>'name','') from auth.users where id=auth.uid()),'Organization owner'),'Owner');
 insert into public.audit_log(org_id,actor_id,action,module) values(o,auth.uid(),'CREATE','organization');return o;end$$;
create function public.save_organization(p_org uuid,p_name text,p_timezone text) returns void language plpgsql security definer set search_path='' as $$begin
 if coalesce(public.my_role(p_org),'') not in ('Owner','Admin') then raise exception 'Forbidden';end if;
 if not exists(select 1 from pg_timezone_names where name=p_timezone) then raise exception 'Invalid timezone';end if;
 update public.organizations set name=btrim(p_name),timezone=p_timezone where id=p_org;
 insert into public.audit_log(org_id,actor_id,action,module) values(p_org,auth.uid(),'UPDATE','organization');end$$;
create function public.save_member(p_org uuid,p_email text,p_name text,p_role text,p_department text,p_designation text,p_manager uuid,p_qa_lead boolean,p_active boolean) returns void language plpgsql security definer set search_path='' as $$declare u uuid; old_role text; ro text:=public.my_role(p_org); begin
 if coalesce(ro,'') not in ('Owner','Admin','HR') then raise exception 'Forbidden';end if;
 select id into u from auth.users where lower(email)=lower(btrim(p_email));if u is null then raise exception 'Create this email in Supabase Authentication first';end if;
 perform pg_advisory_xact_lock(hashtext(p_org::text));
 select role into old_role from public.memberships where org_id=p_org and user_id=u;
 if p_role='Owner' or old_role='Owner' or u=auth.uid() then raise exception 'Owner/self role changes are not supported';end if;
 if ro<>'Owner' and (p_role='Admin' or old_role='Admin' or (ro='HR' and (p_role not in ('Employee','Dev','QA') or coalesce(old_role,'Employee') not in ('Employee','Dev','QA')))) then raise exception 'Role assignment forbidden';end if;
 if p_manager is not null and (not exists(select 1 from public.memberships where org_id=p_org and user_id=p_manager and active) or exists(with recursive chain(uid) as (select p_manager union select m.manager_id from public.memberships m join chain c on m.user_id=c.uid where m.org_id=p_org and m.manager_id is not null) select 1 from chain where uid=u)) then raise exception 'Invalid manager hierarchy';end if;
 insert into public.memberships(org_id,user_id,name,role,department,designation,manager_id,qa_lead,active) values(p_org,u,btrim(p_name),p_role,p_department,p_designation,p_manager,p_qa_lead,p_active) on conflict(org_id,user_id) do update set name=excluded.name,role=excluded.role,department=excluded.department,designation=excluded.designation,manager_id=excluded.manager_id,qa_lead=excluded.qa_lead,active=excluded.active;
 insert into public.audit_log(org_id,actor_id,action,module,record_id) values(p_org,auth.uid(),'UPSERT','employees',u);end$$;
create function public.set_project_member(p_org uuid,p_project uuid,p_user uuid,p_add boolean) returns void language plpgsql security definer set search_path='' as $$begin
 if coalesce(public.my_role(p_org),'') not in ('Owner','Admin','PM') or not exists(select 1 from public.records where org_id=p_org and id=p_project and module='projects' and public.project_access(p_org,p_project)) then raise exception 'Forbidden';end if;
 if not exists(select 1 from public.memberships where org_id=p_org and user_id=p_user and active) then raise exception 'Inactive or invalid member';end if;
 if p_add then insert into public.project_members values(p_org,p_project,p_user) on conflict do nothing;else delete from public.project_members where org_id=p_org and project_id=p_project and user_id=p_user;end if;
 insert into public.audit_log(org_id,actor_id,action,module,record_id,project_id) values(p_org,auth.uid(),case when p_add then 'ADD_MEMBER' else 'REMOVE_MEMBER' end,'projects',p_user,p_project);end$$;
create function public.save_record(p_org uuid,p_module text,p_id uuid,p_version int,p_title text,p_project uuid,p_owner uuid,p_parent uuid,p_sprint uuid,p_status text,p_data jsonb,p_shared boolean) returns uuid language plpgsql security definer set search_path='' as $$
declare old public.records; r public.records; cfg public.module_config; ro text:=public.my_role(p_org); fld jsonb; val jsonb; n numeric; initial text; transition boolean:=false; approving boolean:=false; parent_rec public.records;
begin
 if ro is null then raise exception 'Forbidden';end if;
 perform pg_advisory_xact_lock(hashtext(p_org::text));
 select * into cfg from public.module_config where module=p_module;if not found then raise exception 'Invalid module';end if;
 if not (p_status=any(cfg.statuses)) then raise exception 'Invalid status';end if;
 if jsonb_typeof(p_data) is distinct from 'object' or octet_length(p_data::text)>65000 then raise exception 'Invalid record data';end if;
 if exists(select 1 from jsonb_object_keys(p_data) k where not exists(select 1 from jsonb_array_elements(cfg.fields) f where f->>'key'=k)) then raise exception 'Unexpected field';end if;
 for fld in select * from jsonb_array_elements(cfg.fields) loop
  val:=p_data->(fld->>'key');
  if val is null or val='null'::jsonb or val='""'::jsonb then if (fld->>'required')::boolean then raise exception 'Required field: %',fld->>'label';end if;continue;end if;
  if fld->>'type'='number' then
   if jsonb_typeof(val)<>'number' then raise exception 'Expected number: %',fld->>'label';end if;n:=(val::text)::numeric;
   if n<0 or n>100000000 or (fld->>'key' in ('progress','weight') and n>100) or (fld->>'key'='rating' and (n<1 or n>5 or n<>trunc(n))) or (fld->>'key' in ('minutes','estimate','capacity') and n<>trunc(n)) or (fld->>'key'='minutes' and n>1440) then raise exception 'Number out of range: %',fld->>'label';end if;
  else
   if jsonb_typeof(val)<>'string' then raise exception 'Expected text: %',fld->>'label';end if;
   if fld->>'type'='select' and not ((fld->'options') ? (val#>>'{}')) then raise exception 'Invalid option: %',fld->>'label';end if;
   if fld->>'type'='date' then perform (val#>>'{}')::date;end if;
   if fld->>'type'='time' then perform (val#>>'{}')::time;end if;
   if fld->>'type'='url' and (val#>>'{}') !~* '^https?://' then raise exception 'Only HTTP(S) links are allowed';end if;
  end if;
 end loop;
 if coalesce(p_data->>'start','')<>'' and coalesce(p_data->>'due','')<>'' and (p_data->>'start')::date>(p_data->>'due')::date then raise exception 'End date precedes start';end if;
 if p_module='projects' and (p_project is not null or p_parent is not null or p_sprint is not null) then raise exception 'Project cannot have a parent project';end if;
 if cfg.project_required and p_project is null then raise exception 'Project is required';end if;
 if p_project is not null and (not exists(select 1 from public.records where org_id=p_org and id=p_project and module='projects') or not public.project_access(p_org,p_project)) then raise exception 'Invalid or inaccessible project';end if;
 if not exists(select 1 from public.memberships where org_id=p_org and user_id=p_owner and active and role not in ('Client','Auditor')) then raise exception 'Invalid record owner';end if;
 if p_project is not null and not exists(select 1 from public.project_members where org_id=p_org and project_id=p_project and user_id=p_owner) and not exists(select 1 from public.memberships where org_id=p_org and user_id=p_owner and role in ('Owner','Admin')) then raise exception 'Owner must be a project member';end if;
 if p_parent is not null then
  if p_module<>'tasks' then raise exception 'Parent only supported for tasks';end if;
  select * into parent_rec from public.records where org_id=p_org and id=p_parent and module='tasks' and project_id=p_project;
  if not found or not public.can_read(parent_rec) then raise exception 'Invalid parent';end if;
  if p_id is not null and exists(with recursive ancestors(id,parent_id) as (select id,parent_id from public.records where id=p_parent union select t.id,t.parent_id from public.records t join ancestors a on t.id=a.parent_id where t.org_id=p_org) select 1 from ancestors where id=p_id) then raise exception 'Parent cycle';end if;
 end if;
 if p_sprint is not null and (p_module not in ('tasks','bugs') or not exists(select 1 from public.records where org_id=p_org and id=p_sprint and module='sprints' and project_id=p_project)) then raise exception 'Sprint must belong to selected project';end if;
 if p_module='bugs' and (p_sprint is null or coalesce(btrim(p_data->>'repro'),'')='') then raise exception 'Bug requires sprint and reproduction steps';end if;
 if p_module in ('daily','time') and coalesce(p_data->>'date','')='' then raise exception 'Work date required';end if;
 if p_module='daily' and (select coalesce(sum((data->>'minutes')::numeric),0) from public.records where org_id=p_org and module='daily' and owner_id=p_owner and data->>'date'=p_data->>'date' and id is distinct from p_id and status<>'Rejected')+coalesce((p_data->>'minutes')::numeric,0)>1440 then raise exception 'Daily duration exceeds 1440 minutes';end if;
 if p_module='time' and p_data->>'type'='Timesheet' and (select coalesce(sum((data->>'minutes')::numeric),0) from public.records where org_id=p_org and module='time' and owner_id=p_owner and data->>'date'=p_data->>'date' and data->>'type'='Timesheet' and id is distinct from p_id and status<>'Rejected')+coalesce((p_data->>'minutes')::numeric,0)>1440 then raise exception 'Daily timesheet duration exceeds 1440 minutes';end if;
 if p_module='daily' and coalesce(btrim(p_data->>'description'),'')='' then raise exception 'Work description required';end if;
 if p_module='leave' and (coalesce(p_data->>'start','')='' or coalesce(p_data->>'due','')='') then raise exception 'Leave dates required';end if;
 if p_module='leave' and exists(select 1 from public.records l where l.org_id=p_org and l.module='leave' and l.owner_id=p_owner and l.id is distinct from p_id and l.status in ('Submitted','Approved') and p_status in ('Submitted','Approved') and (l.data->>'start')::date <= (p_data->>'due')::date and (l.data->>'due')::date >= (p_data->>'start')::date) then raise exception 'Overlapping leave request';end if;
 if p_module='performance' and p_data ? 'rating' and p_data->'rating'<>'null'::jsonb and ro<>'HR' then raise exception 'Only HR may enter human ratings in this version';end if;
 r.org_id:=p_org;r.module:=p_module;r.project_id:=p_project;r.parent_id:=p_parent;r.sprint_id:=p_sprint;r.owner_id:=p_owner;r.created_by:=auth.uid();r.title:=btrim(p_title);r.status:=p_status;r.data:=p_data;r.shared:=p_shared;
 initial:=cfg.statuses[1];
 if p_id is null then
  r.id:=gen_random_uuid();
  if p_module='projects' and ro not in ('Owner','Admin','PM') then raise exception 'Project creation forbidden';end if;
  if not public.can_write(r) then raise exception 'Create forbidden';end if;
  if p_status<>initial then raise exception 'New records must start in %',initial;end if;
  if ro not in ('Owner','Admin','PM','Lead','HR') and p_owner<>auth.uid() and p_module<>'bugs' then raise exception 'Cannot assign other users';end if;
 else
  select * into old from public.records where org_id=p_org and id=p_id and module=p_module for update;
  if not found or not public.can_read(old) then raise exception 'Not found';end if;
  if old.version<>p_version then raise exception 'Record changed; reload before saving';end if;
  r.id:=old.id;r.created_by:=old.created_by;
  if old.project_id is distinct from p_project or old.owner_id is distinct from p_owner then
   if ro not in ('Owner','Admin','PM','Lead') or p_module in ('daily','time','leave','performance') then raise exception 'Reassignment forbidden';end if;
   if old.project_id is distinct from p_project then raise exception 'Project cannot change after creation';end if;
  end if;
  transition:=old.status<>p_status;
  approving:=transition and p_status in ('Approved','Rejected','Clarification Requested','Changes Requested') and p_module in ('phases','requirements','daily','time','leave','reviews','release','documents','performance');
  if approving then
   if old.status<>'Submitted' or not public.can_approve(old) or (r.title,r.data,r.owner_id,r.project_id,r.parent_id,r.sprint_id,r.shared) is distinct from (old.title,old.data,old.owner_id,old.project_id,old.parent_id,old.sprint_id,old.shared) then raise exception 'Approval forbidden or evidence modified';end if;
  else
   if not public.can_write(old) or not public.can_write(r) then raise exception 'Edit forbidden';end if;
   if p_module in ('phases','requirements','daily','time','leave','reviews','documents','performance','release') then
    if old.status in ('Approved','Submitted','Deployed','Failed','Rolled Back') then
     if not (p_module='release' and old.status='Approved' and p_status in ('Deployed','Failed') or p_module='release' and old.status in ('Deployed','Failed') and p_status='Rolled Back') then raise exception 'Approved or submitted records are locked';end if;
     if coalesce(btrim(p_data->>'verification'),'')='' then raise exception 'Deployment verification required';end if;
    elsif transition and not (p_status='Submitted' or p_status=initial or p_module='phases' and p_status='In Progress') then raise exception 'Invalid review transition';end if;
   end if;
   if p_module='bugs' and transition then
    if not (case old.status when 'New' then p_status in ('Assigned','Rejected','Duplicate','Deferred') when 'Assigned' then p_status in ('In Progress','Deferred') when 'In Progress' then p_status in ('Fixed','Deferred') when 'Fixed' then p_status='Ready for Retest' when 'Ready for Retest' then p_status in ('Retested','Reopened') when 'Retested' then p_status in ('Closed','Reopened') when 'Closed' then p_status='Reopened' when 'Reopened' then p_status in ('Assigned','In Progress') when 'Deferred' then p_status='Assigned' else false end) then raise exception 'Invalid bug transition';end if;
    if p_status in ('Retested','Closed','Reopened','Rejected','Duplicate') and (ro not in ('Owner','Admin','PM','QA','Lead') or ro='QA' and p_status in ('Closed','Rejected','Duplicate') and not exists(select 1 from public.memberships where org_id=p_org and user_id=auth.uid() and qa_lead)) then raise exception 'QA authority required';end if;
    if p_status in ('Fixed','Retested','Closed') and coalesce(btrim(p_data->>'resolution'),'')='' then raise exception 'Resolution or retest evidence required';end if;
   end if;
  end if;
 end if;
 if (p_id is null and p_shared or p_id is not null and p_shared is distinct from old.shared) and (ro not in ('Owner','Admin','PM') or p_module not in ('projects','tasks','sprints','testing','bugs','release','documents')) then raise exception 'Client sharing forbidden';end if;
 if p_module='release' and p_status='Approved' and exists(select 1 from public.records b where b.org_id=p_org and b.project_id=p_project and b.module='bugs' and b.data->>'severity' in ('Critical','Blocker') and b.status not in ('Closed','Rejected','Duplicate')) then raise exception 'Open critical/blocker defects prevent approval';end if;
 if p_id is null then
  insert into public.records(id,org_id,module,project_id,parent_id,sprint_id,owner_id,created_by,title,status,data,shared) values(r.id,p_org,p_module,p_project,p_parent,p_sprint,p_owner,auth.uid(),r.title,p_status,p_data,p_shared);
  if p_module='projects' then insert into public.project_members values(p_org,r.id,auth.uid()) on conflict do nothing;insert into public.project_members values(p_org,r.id,p_owner) on conflict do nothing;end if;
 else update public.records set title=r.title,owner_id=p_owner,parent_id=p_parent,sprint_id=p_sprint,status=p_status,data=p_data,shared=p_shared,version=version+1,updated_at=now() where id=r.id;
 end if;
 insert into public.audit_log(org_id,actor_id,action,module,record_id,project_id,detail) values(p_org,auth.uid(),case when p_id is null then 'CREATE' when approving then 'REVIEW' else 'UPDATE' end,p_module,r.id,case when p_module='projects' then r.id else p_project end,jsonb_build_object('status',p_status));
 if p_owner<>auth.uid() then insert into public.notifications(org_id,user_id,record_id,message) values(p_org,p_owner,r.id,'A work record was assigned or updated');end if;
 if p_status='Submitted' then insert into public.notifications(org_id,user_id,record_id,message) select p_org,m.manager_id,r.id,'A work record is awaiting review' from public.memberships m where m.org_id=p_org and m.user_id=p_owner and m.manager_id is not null;end if;
 return r.id;
end$$;
create function public.mark_notification(p_org uuid,p_id uuid) returns void language sql security definer set search_path='' as $$update public.notifications set read_at=now() where org_id=p_org and id=p_id and user_id=auth.uid() and public.my_role(p_org) is not null$$;
-- Explicit function ACLs; revoke default PUBLIC execution for application functions.
revoke execute on function public.my_role(uuid),public.my_permission(uuid,text),public.is_manager(uuid,uuid),public.project_access(uuid,uuid),public.can_read(public.records),public.can_approve(public.records),public.can_write(public.records),public.create_organization(text),public.save_organization(uuid,text,text),public.save_member(uuid,text,text,text,text,text,uuid,boolean,boolean),public.set_project_member(uuid,uuid,uuid,boolean),public.save_record(uuid,text,uuid,int,text,uuid,uuid,uuid,uuid,text,jsonb,boolean),public.mark_notification(uuid,uuid) from public,anon;
grant execute on function public.my_role(uuid),public.my_permission(uuid,text),public.is_manager(uuid,uuid),public.project_access(uuid,uuid),public.can_read(public.records),public.can_approve(public.records),public.can_write(public.records),public.create_organization(text),public.save_organization(uuid,text,text),public.save_member(uuid,text,text,text,text,text,uuid,boolean,boolean),public.set_project_member(uuid,uuid,uuid,boolean),public.save_record(uuid,text,uuid,int,text,uuid,uuid,uuid,uuid,text,jsonb,boolean),public.mark_notification(uuid,uuid) to authenticated;
commit;

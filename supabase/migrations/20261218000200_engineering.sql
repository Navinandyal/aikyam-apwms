-- Additive engineering, QA and release workflow. Apply after the attendance/company upgrade.
begin;
insert into public.module_config(module,area,project_required,statuses,fields) values ('tasks','tasks',true,array['New','To Do','In Progress','In Review','Blocked','Done','Cancelled'],'[{"key":"type","label":"Work item type","type":"select","options":["Initiative","Epic","Feature","Story","Task","Daily Task","Subtask","Requirement","Change Request","Technical Debt","Research","Improvement","Risk","Issue","Milestone"],"required":false},{"key":"priority","label":"Priority","type":"select","options":["Low","Medium","High","Critical"],"required":false},{"key":"due","label":"Due date","type":"date","options":[],"required":false},{"key":"estimate","label":"Estimated minutes","type":"number","options":[],"required":false},{"key":"progress","label":"Completion (%)","type":"number","options":[],"required":false},{"key":"description","label":"Description / acceptance criteria","type":"textarea","options":[],"required":false},{"key":"area","label":"Area path","type":"text","options":[],"required":false},{"key":"points","label":"Story points","type":"number","options":[],"required":false},{"key":"remaining","label":"Remaining work (minutes)","type":"number","options":[],"required":false},{"key":"tags","label":"Tags (comma separated)","type":"text","options":[],"required":false},{"key":"discipline","label":"Development discipline","type":"select","options":["Frontend","Backend","API","Database","Integration","DevOps","Mobile","Other"],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('development','development',true,array['New','To Do','In Progress','In Review','Blocked','Done','Cancelled'],'[{"key":"discipline","label":"Discipline","type":"select","options":["Frontend","Backend","API","Database","Integration","DevOps","Mobile","Other"],"required":false},{"key":"work_id","label":"Work item","type":"text","options":[],"required":false},{"key":"provider","label":"Repository provider","type":"select","options":["GitHub","GitLab","Bitbucket","Azure Repos","Other"],"required":false},{"key":"link_type","label":"Reference type","type":"select","options":["Branch","Commit","Pull request"],"required":false},{"key":"branch","label":"Repository / branch","type":"text","options":[],"required":false},{"key":"url","label":"Code reference URL","type":"url","options":[],"required":false},{"key":"pr_state","label":"Pull request state","type":"select","options":["Open","Merged","Closed"],"required":false},{"key":"description","label":"Development notes","type":"textarea","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('reviews','development',true,array['Draft','Submitted','In Review','Changes Requested','Approved','Rejected','Dismissed'],'[{"key":"work_id","label":"Work item","type":"text","options":[],"required":false},{"key":"reviewer_id","label":"Assigned reviewer","type":"text","options":[],"required":false},{"key":"url","label":"Pull request URL","type":"url","options":[],"required":false},{"key":"repository","label":"Repository","type":"text","options":[],"required":false},{"key":"description","label":"Review notes","type":"textarea","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('bugs','testing',true,array['New','Assigned','In Progress','Fixed','Ready for Retest','Retested','Closed','Reopened','Rejected','Duplicate','Deferred'],'[{"key":"severity","label":"Severity","type":"select","options":["Trivial","Minor","Major","Critical","Blocker"],"required":false},{"key":"priority","label":"Priority","type":"select","options":["Low","Medium","High","Critical"],"required":false},{"key":"environment","label":"Environment","type":"select","options":["Development","QA","Testing","Staging","Production","UAT","Demo"],"required":false},{"key":"area","label":"Area path","type":"text","options":[],"required":false},{"key":"repro","label":"Reproduction steps","type":"textarea","options":[],"required":false},{"key":"expected","label":"Expected result","type":"textarea","options":[],"required":false},{"key":"actual","label":"Actual result","type":"textarea","options":[],"required":false},{"key":"system","label":"System information","type":"textarea","options":[],"required":false},{"key":"build","label":"Found in build","type":"text","options":[],"required":false},{"key":"integratedBuild","label":"Fixed in build","type":"text","options":[],"required":false},{"key":"evidence","label":"Evidence URL","type":"url","options":[],"required":false},{"key":"resolution","label":"Resolution / retest evidence","type":"textarea","options":[],"required":false},{"key":"test_result_id","label":"Failed test result","type":"text","options":[],"required":false},{"key":"duplicate_id","label":"Duplicate of bug","type":"text","options":[],"required":false},{"key":"related_work_id","label":"Related work item","type":"text","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('release','release',true,array['Draft','Submitted','Approved','Rejected','Deployed','Failed','Rolled Back'],'[{"key":"environment","label":"Environment","type":"select","options":["Development","QA","Testing","Staging","Production","UAT","Demo"],"required":false},{"key":"due","label":"Planned date","type":"date","options":[],"required":false},{"key":"run_id","label":"Required test run","type":"text","options":[],"required":false},{"key":"gate","label":"Release notes / included work","type":"textarea","options":[],"required":false},{"key":"rollback","label":"Rollback plan","type":"textarea","options":[],"required":false},{"key":"verification","label":"Deployment verification","type":"textarea","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('testplans','testing',true,array['Draft','Active','Completed','Archived'],'[{"key":"component","label":"Component / module","type":"text","options":[],"required":false},{"key":"objectives","label":"Objectives","type":"textarea","options":[],"required":false},{"key":"scope","label":"Test scope","type":"textarea","options":[],"required":false},{"key":"environment","label":"Test environment","type":"select","options":["Development","QA","Testing","Staging","Production","UAT","Demo"],"required":false},{"key":"start","label":"Start date","type":"date","options":[],"required":false},{"key":"due","label":"End date","type":"date","options":[],"required":false},{"key":"entry","label":"Entry criteria","type":"textarea","options":[],"required":false},{"key":"exit","label":"Exit criteria","type":"textarea","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('testcases','testing',true,array['Draft','Ready','Obsolete'],'[{"key":"plan_id","label":"Test plan","type":"text","options":[],"required":false},{"key":"work_id","label":"Requirement / story","type":"text","options":[],"required":false},{"key":"type","label":"Test type","type":"select","options":["Functional","Integration","Regression","Performance","Security","UAT","Smoke","API","Usability","Accessibility","Negative"],"required":false},{"key":"priority","label":"Priority","type":"select","options":["Low","Medium","High","Critical"],"required":false},{"key":"preconditions","label":"Preconditions","type":"textarea","options":[],"required":false},{"key":"steps","label":"Ordered test steps (one per line)","type":"textarea","options":[],"required":false},{"key":"expected","label":"Expected result","type":"textarea","options":[],"required":false},{"key":"automation_ref","label":"Automation reference","type":"text","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('testruns','testing',true,array['Planned','In Progress','Completed','Aborted'],'[{"key":"plan_id","label":"Test plan","type":"text","options":[],"required":false},{"key":"environment","label":"Environment","type":"select","options":["Development","QA","Testing","Staging","Production","UAT","Demo"],"required":false},{"key":"build","label":"Build / version","type":"text","options":[],"required":false},{"key":"notes","label":"Run notes","type":"textarea","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('testresults','testing',true,array['Not Executed','Passed','Failed','Blocked','Retest Required','Not Applicable'],'[{"key":"run_id","label":"Test run","type":"text","options":[],"required":false},{"key":"case_id","label":"Test case","type":"text","options":[],"required":false},{"key":"case_version","label":"Case version","type":"number","options":[],"required":false},{"key":"snapshot","label":"Case snapshot","type":"textarea","options":[],"required":false},{"key":"actual","label":"Actual result / reason","type":"textarea","options":[],"required":false},{"key":"evidence","label":"Evidence URL","type":"url","options":[],"required":false},{"key":"bug_id","label":"Linked defect","type":"text","options":[],"required":false},{"key":"no_defect","label":"Reason no defect is required","type":"textarea","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
insert into public.module_config(module,area,project_required,statuses,fields) values ('releaseqa','testing',true,array['Draft','Approved','Rejected'],'[{"key":"release_id","label":"Release","type":"text","options":[],"required":false},{"key":"notes","label":"QA sign-off evidence","type":"textarea","options":[],"required":false}]'::jsonb) on conflict(module) do update set statuses=excluded.statuses,fields=excluded.fields;
create or replace function public.can_read(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare role_name text:=public.my_role(r.org_id); perm text; ar text; p uuid;
begin
 if role_name is null then return false; end if;
 select area into ar from public.module_config where module=r.module; perm:=public.my_permission(r.org_id,ar);
 if role_name='Employee' and r.module in ('bugs','release') then return r.project_id is not null and public.project_access(r.org_id,r.project_id);end if;
 if perm='-' then return false; end if;
 p:=case when r.module='projects' then r.id else r.project_id end;
 if role_name='Client' then return perm='S' and r.shared and public.project_access(r.org_id,p) and (r.module='projects' or exists(select 1 from public.records pr where pr.id=p and pr.org_id=r.org_id and pr.shared)); end if;
 if r.module='performance' then return r.owner_id=auth.uid() or role_name='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module='leave' then return r.owner_id=auth.uid() or role_name='HR' or public.is_manager(r.org_id,r.owner_id); end if;
 if r.module in ('daily','time') then return r.owner_id=auth.uid() or role_name in ('Owner','Admin') or ((p is null or public.project_access(r.org_id,p)) and ((role_name not in ('Client','Auditor') and public.is_manager(r.org_id,r.owner_id)) or (role_name='PM' and p is not null))); end if;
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
 if r.module in ('phases','requirements') then return public.apwms_delivery_manager(r.org_id) and public.project_access(r.org_id,r.project_id);end if;
 if r.module='reviews' and coalesce(r.data->>'reviewer_id','')<>'' then return r.data->>'reviewer_id'=auth.uid()::text and ro in ('Owner','Admin','Lead','Dev');end if;
 if r.module in ('documents','reviews') then return ro in ('Owner','Admin','PM','Lead'); end if;
 return false; end$$;
create or replace function public.can_write(r public.records) returns boolean language plpgsql stable security definer set search_path='' as $$
declare ro text:=public.my_role(r.org_id); perm text; ar text; p uuid; begin
 if ro is null or ro in ('Client','Auditor') then return false; end if;
 select area into ar from public.module_config where module=r.module; perm:=public.my_permission(r.org_id,ar);
 p:=case when r.module='projects' then r.id else r.project_id end;
 if r.module='projects' then return public.apwms_delivery_manager(r.org_id) and
  (public.project_access(r.org_id,p) or not exists(select 1 from public.records where org_id=r.org_id and id=r.id));end if;
 if r.module in ('daily','time') then return r.owner_id=auth.uid() and (p is null or public.project_access(r.org_id,p)); end if;
 if r.module='leave' then return r.owner_id=auth.uid() and perm in ('O','M','C'); end if;
 if r.module='performance' then return (ro='HR' or (r.owner_id=auth.uid() and perm='O')) and not (ro='HR' and r.owner_id=auth.uid()); end if;
 if p is not null and not public.project_access(r.org_id,p) then return false; end if;
 if r.module in ('phases','requirements') then return p is not null and public.apwms_delivery_manager(r.org_id) and public.project_access(r.org_id,p);end if;
 if r.module='tasks' then return p is not null and public.project_access(r.org_id,p) and perm in ('M','MA','E','EA') and (public.apwms_delivery_manager(r.org_id) or r.owner_id=auth.uid());end if;
 if r.module='sprints' then return p is not null and public.project_access(r.org_id,p) and (public.apwms_delivery_manager(r.org_id) or exists(select 1 from public.memberships where org_id=r.org_id and user_id=auth.uid() and role_code='SM' and active));end if;
 if r.module='bugs' and ro='Employee' then return r.status='New' and r.created_by=auth.uid() and r.owner_id=auth.uid();end if;
 if r.module='release' then return ro in ('Owner','Admin','PM');end if;
 if r.module='releaseqa' then return exists(select 1 from public.memberships where org_id=r.org_id and user_id=auth.uid() and active and qa_lead);end if;
 if r.module in ('testplans','testcases','testruns') then return ro in ('Owner','Admin','PM') or exists(select 1 from public.memberships where org_id=r.org_id and user_id=auth.uid() and active and qa_lead) or (r.module='testcases' and ro='QA' and (r.owner_id=auth.uid() or r.created_by=auth.uid()));end if;
 if r.module='testresults' then return ro in ('Owner','Admin','PM') or exists(select 1 from public.memberships where org_id=r.org_id and user_id=auth.uid() and active and qa_lead) or (ro in ('QA','Dev') and r.owner_id=auth.uid());end if;
 if r.module in ('development','reviews') then return ro in ('Owner','Admin','Lead') or ro='Dev' and (r.created_by=auth.uid() or r.owner_id=auth.uid() or r.module='reviews' and r.data->>'reviewer_id'=auth.uid()::text);end if;
 if perm in ('M','MA') then return true; end if;
 if perm in ('E','EA') then return ro='Lead' or r.owner_id=auth.uid() or r.created_by=auth.uid() or (ro='QA' and r.module in ('bugs','testing')); end if;
 return false; end$$;


create or replace function public.save_record(p_org uuid,p_module text,p_id uuid,p_version int,p_title text,p_project uuid,p_owner uuid,p_parent uuid,p_sprint uuid,p_status text,p_data jsonb,p_shared boolean) returns uuid language plpgsql security definer set search_path='' as $$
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
  if p_module not in ('tasks','bugs') then raise exception 'Parent only supported for work items and bugs';end if;
  select * into parent_rec from public.records where org_id=p_org and id=p_parent and module in ('tasks','bugs') and project_id=p_project;
  if not found or not public.can_read(parent_rec) then raise exception 'Invalid parent';end if;
  if p_id is not null and exists(with recursive ancestors(id,parent_id) as (select id,parent_id from public.records where id=p_parent union select t.id,t.parent_id from public.records t join ancestors a on t.id=a.parent_id where t.org_id=p_org) select 1 from ancestors where id=p_id) then raise exception 'Parent cycle';end if;
 end if;
 if p_sprint is not null and (p_module not in ('tasks','bugs') or not exists(select 1 from public.records where org_id=p_org and id=p_sprint and module='sprints' and project_id=p_project)) then raise exception 'Sprint must belong to selected project';end if;
 if p_module='bugs' and coalesce(btrim(p_data->>'repro'),'')='' then raise exception 'Bug requires reproduction steps';end if;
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
  if p_module='projects' then
   if not public.apwms_delivery_manager(p_org) then raise exception 'Project creation forbidden';end if;
   if ro not in ('Owner','Admin') and p_owner<>auth.uid() then raise exception 'Create with yourself as manager; transfer ownership to an assigned manager afterwards';end if;
  end if;
  if not public.can_write(r) then raise exception 'Create forbidden';end if;
  if p_status<>initial then raise exception 'New records must start in %',initial;end if;
  if ro not in ('Owner','Admin','PM','Lead','HR') and p_owner<>auth.uid() and p_module<>'bugs' and not (p_module in ('testplans','testcases','testruns') and exists(select 1 from public.memberships where org_id=p_org and user_id=auth.uid() and qa_lead and active)) and not (p_module in ('tasks','projects','phases','requirements','sprints') and public.apwms_delivery_manager(p_org)) then raise exception 'Cannot assign other users';end if;
 else
  select * into old from public.records where org_id=p_org and id=p_id and module=p_module for update;
  if not found or not public.can_read(old) then raise exception 'Not found';end if;
  if old.version<>p_version then raise exception 'Record changed; reload before saving';end if;
  r.id:=old.id;r.created_by:=old.created_by;
  if old.project_id is distinct from p_project or old.owner_id is distinct from p_owner then
   if (ro not in ('Owner','Admin','PM','Lead') and not (p_module in ('testplans','testcases','testruns','testresults') and exists(select 1 from public.memberships where org_id=p_org and user_id=auth.uid() and qa_lead and active)) and not (p_module in ('tasks','projects','phases','requirements','sprints') and public.apwms_delivery_manager(p_org))) or p_module in ('daily','time','leave','performance') then raise exception 'Reassignment forbidden';end if;
   if old.project_id is distinct from p_project then raise exception 'Project cannot change after creation';end if;
  end if;
  transition:=old.status<>p_status;
  approving:=transition and p_status in ('Approved','Rejected','Clarification Requested','Changes Requested') and p_module in ('phases','requirements','daily','time','leave','reviews','release','documents','performance');
  if approving then
   if (old.status<>'Submitted' and not (p_module='reviews' and old.status='In Review')) or not public.can_approve(old) or (r.title,r.data,r.owner_id,r.project_id,r.parent_id,r.sprint_id,r.shared) is distinct from (old.title,old.data,old.owner_id,old.project_id,old.parent_id,old.sprint_id,old.shared) then raise exception 'Approval forbidden or evidence modified';end if;
  else
   if not public.can_write(old) or not public.can_write(r) then raise exception 'Edit forbidden';end if;
   if p_module in ('phases','requirements','daily','time','leave','reviews','documents','performance','release') then
    if p_module='reviews' and old.status='Submitted' and p_status='In Review' and old.data->>'reviewer_id'=auth.uid()::text and r.data=old.data then null;
    elsif p_module='reviews' and p_status='Dismissed' and old.status in ('Draft','Submitted','In Review','Changes Requested') and ro in ('Owner','Admin','Lead') and coalesce(btrim(p_data->>'description'),'')<>'' then null;
    elsif old.status in ('Approved','Submitted','Deployed','Failed','Rolled Back','In Review','Dismissed') then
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
 if p_module='release' and p_status='Approved' and exists(select 1 from public.records b where b.org_id=p_org and b.project_id=p_project and b.module='bugs' and b.data->>'severity' in ('Critical','Blocker') and b.status not in ('Retested','Closed','Rejected','Duplicate')) then raise exception 'Open critical/blocker defects prevent approval';end if;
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
create or replace function public.apwms_validate_record_v6() returns trigger language plpgsql security definer set search_path='' as $$
declare required_keys text[]; k text; v text; fld jsonb;
begin
 -- Trusted demo seed and maintenance are not end-user record submissions.
 if auth.role() is distinct from 'authenticated' then return new; end if;
 -- Preserve historical approvals and allow lifecycle reassignment without changing old evidence.
 if TG_OP='UPDATE' then
   if (new.title,new.data,new.module,new.status) is not distinct from (old.title,old.data,old.module,old.status) then return new; end if;
   if new.module in ('phases','requirements','daily','time','leave','reviews','release','documents','performance') and old.status='Submitted' and new.status in ('Approved','Rejected','Clarification Requested','Changes Requested') and new.data=old.data then return new;end if;
 end if;
 required_keys:=case new.module
 when 'projects' then array['key','methodology','start','due','scope'] when 'phases' then array['weight','progress','start','due']
 when 'requirements' then array['type','priority','criteria'] when 'tasks' then array['type','priority'] when 'sprints' then array['start','due','goal']
 when 'daily' then array['date','minutes','description','plan'] when 'time' then array['type','date'] when 'leave' then array['type','start','due','half']
 when 'development' then array['discipline','description'] when 'reviews' then array['url'] when 'testing' then array['type','steps','expected']
 when 'testplans' then array['objectives','scope','environment','start','due'] when 'testcases' then array['plan_id','type','priority','steps','expected'] when 'testruns' then array['plan_id','environment','build'] when 'testresults' then array['run_id','case_id','case_version','snapshot'] when 'releaseqa' then array['release_id','notes']
 when 'bugs' then array['severity','priority','environment','repro','actual','expected'] when 'release' then array['environment','due','gate','rollback']
 when 'documents' then array['category','version','url'] when 'collaboration' then array['type','message'] when 'performance' then array['cycle','goal'] else array[]::text[] end;
 foreach k in array required_keys loop if coalesce(btrim(new.data->>k),'')='' then raise exception 'Required field: %',k;end if;end loop;
 for fld in select jsonb_array_elements(fields) from public.module_config where module=new.module loop
   k:=fld->>'key';v:=new.data->>k;if v is null then continue;end if;
   if fld->>'type' in ('text','textarea') and (length(btrim(v))<1 or length(btrim(v))>case when k='snapshot' then 60000 when fld->>'type'='textarea' then 20000 else 500 end) then raise exception 'Invalid text length: %',k;end if;
   if fld->>'type'='url' and v !~* '^https?://[^[:space:]@/]+([/?#][^[:space:]]*)?$' then raise exception 'Invalid HTTP(S) URL: %',k;end if;
   if fld->>'type'='date' and (v !~ '^\d{4}-\d{2}-\d{2}$' or to_char(v::date,'YYYY-MM-DD')<>v) then raise exception 'Invalid date: %',k;end if;
   if fld->>'type'='time' and v !~ '^([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$' then raise exception 'Invalid time: %',k;end if;
   if k='remaining' and v::numeric<>trunc(v::numeric) then raise exception 'Remaining minutes must be an integer';end if;
 end loop;
 if new.module='projects' then
  if length(btrim(new.title))<3 or coalesce(new.data->>'key','') !~ '^[A-Z][A-Z0-9]{1,9}$' then raise exception 'Invalid project name or key';end if;
  perform pg_advisory_xact_lock(hashtext(new.org_id::text));
  if exists(select 1 from public.records r where r.org_id=new.org_id and r.module='projects' and r.id<>new.id and (upper(r.data->>'key')=new.data->>'key' or lower(btrim(r.title))=lower(btrim(new.title)))) then raise exception 'Project name and key must be unique';end if;
  if TG_OP='UPDATE' then if old.data->>'key' is distinct from new.data->>'key' and exists(select 1 from public.records where org_id=new.org_id and project_id=new.id and module in ('tasks','bugs')) then raise exception 'Project key is locked after work item creation';end if;end if;
 end if;
 if new.module='time' then
  if new.data->>'type'='Timesheet' and coalesce((new.data->>'minutes')::numeric,0) not between 1 and 1440 then raise exception 'Logged minutes must be 1–1440';end if;
  if new.data->>'type'='Attendance' then
   if coalesce(new.data->>'attendance','')='' then raise exception 'Attendance status required';end if;
   if new.data->>'attendance'='Present' and (coalesce(new.data->>'checkin','')='' or coalesce(new.data->>'checkout','')='') then raise exception 'Check-in and check-out required';end if;
   if new.data ? 'checkin' and new.data ? 'checkout' and (new.data->>'checkout')::time <= (new.data->>'checkin')::time then raise exception 'Check-out must follow check-in';end if;
  end if;
 end if;
 if new.module='leave' and new.data->>'half'<>'Full day' and new.data->>'start'<>new.data->>'due' then raise exception 'Half-day leave must be on a single date';end if;
 if new.module='testing' and new.status in ('Passed','Failed') and coalesce(btrim(new.data->>'actual'),'')='' then raise exception 'Actual result required';end if;
 if new.module='bugs' and new.status in ('Fixed','Retested','Closed') and coalesce(btrim(new.data->>'resolution'),'')='' then raise exception 'Fix or retest evidence required';end if;
 return new;
end$$;


-- Same-project typed relationship validation; IDs remain opaque client references.
create or replace function public.eng_link(o uuid,p uuid,i text,mods text[]) returns public.records language plpgsql stable security definer set search_path='' as $$
declare r public.records;
begin
 select * into r from public.records where org_id=o and project_id=p and id::text=i and module=any(mods);
 if not found then raise exception 'Select a valid linked record in this project'; end if;
 return r;
end$$;
revoke all on function public.eng_link(uuid,uuid,text,text[]) from public,anon,authenticated;
create or replace function public.eng_gate(o uuid,p uuid,rid uuid,d jsonb) returns void language plpgsql security definer set search_path='' as $$
declare r public.records; n int; passed int;
begin
 if d->>'environment'<>'Production' then return;end if;
 r:=public.eng_link(o,p,d->>'run_id',array['testruns']);
 if r.status<>'Completed' or r.data->>'environment' not in ('QA','Testing','Staging','UAT','Production') then raise exception 'Production gate: complete a QA test run first';end if;
 select count(*),count(*) filter(where status='Passed') into n,passed from public.records where org_id=o and project_id=p and module='testresults' and data->>'run_id'=r.id::text and status<>'Not Applicable';
 if n=0 or passed*100<n*95 or exists(select 1 from public.records where org_id=o and project_id=p and module='testresults' and data->>'run_id'=r.id::text and (status not in ('Passed','Failed','Not Applicable') or status='Failed' and (data->>'snapshot')::jsonb->>'priority'='Critical')) then raise exception 'Production gate: requires 100%% execution, 95%% pass rate and no critical failures';end if;
 if exists(select 1 from public.records where org_id=o and project_id=p and module='bugs' and data->>'severity' in ('Blocker','Critical') and status not in ('Retested','Closed','Rejected','Duplicate')) then raise exception 'Production gate: open blocker or critical defects';end if;
 if not exists(select 1 from public.records where org_id=o and project_id=p and module='releaseqa' and data->>'release_id'=rid::text and status='Approved') then raise exception 'Production gate: independent QA lead sign-off required';end if;
end$$;
revoke all on function public.eng_gate(uuid,uuid,uuid,jsonb) from public,anon,authenticated;

create or replace function public.eng_guard() returns trigger language plpgsql security definer set search_path='' as $$
declare x public.records; y public.records; k text; ro text:=public.my_role(new.org_id); d jsonb:=new.data; qa boolean; changed boolean;
begin
 if auth.role() is distinct from 'authenticated' then return new;end if;
 select exists(select 1 from public.memberships where org_id=new.org_id and user_id=auth.uid() and active and qa_lead) into qa;
 changed:=tg_op='INSERT' or new.status is distinct from old.status;
 -- Optional references on old records remain editable; new structured records require links.
 if new.module in ('tasks','development','reviews','testcases','bugs') then
  if coalesce(d->>'work_id','')<>'' then x:=public.eng_link(new.org_id,new.project_id,d->>'work_id',case when new.module='testcases' then array['tasks','requirements'] else array['tasks','bugs'] end);end if;
 end if;
 if new.module in ('development','reviews') and coalesce(d->>'work_id','')='' and tg_op='INSERT' then raise exception 'Link the engineering record to a work item';end if;
 if new.module='development' and tg_op='INSERT' and (coalesce(d->>'link_type','')='' or coalesce(d->>'provider','')='' or coalesce(d->>'url','')='') then raise exception 'Provider, reference type and URL are required';end if;
 if new.module='development' and coalesce(d->>'link_type','')<>'' then
  if coalesce(d->>'url','') !~ '^https://[^[:space:]@/]+/' or coalesce(d->>'provider','')='' then raise exception 'Select provider and HTTPS code reference';end if;
  if (d->>'provider'='GitHub' and d->>'url' !~* '^https://github\.com/[^/]+/[^/]+/(tree|commit|pull)/') or (d->>'provider'='GitLab' and d->>'url' !~* '^https://[^/]+/.+/-/(tree|commit|merge_requests)/') or (d->>'provider'='Bitbucket' and d->>'url' !~* '^https://bitbucket\.org/[^/]+/[^/]+/(src|commits|pull-requests)/') or (d->>'provider'='Azure Repos' and d->>'url' !~* '^https://(dev\.azure\.com|[^/]+\.visualstudio\.com)/.+/_git/') then raise exception 'Repository provider and reference URL do not match';end if;
 end if;
 if new.module='reviews' and (tg_op='INSERT' or coalesce(d->>'reviewer_id','')<>'') then
  if coalesce(d->>'url','') !~ '^https://[^[:space:]@/]+/' then raise exception 'Use a valid HTTPS pull request URL';end if;
  if coalesce(d->>'reviewer_id','')='' or d->>'reviewer_id'=new.created_by::text or d->>'reviewer_id'=new.owner_id::text or not exists(select 1 from public.memberships m where m.org_id=new.org_id and m.user_id::text=d->>'reviewer_id' and m.active and m.role in ('Owner','Admin','Lead','Dev') and (m.role in ('Owner','Admin') or exists(select 1 from public.project_members pm where pm.org_id=m.org_id and pm.project_id=new.project_id and pm.user_id=m.user_id))) then raise exception 'Select an independent project reviewer';end if;
  if changed and new.status='In Review' and d->>'reviewer_id'<>auth.uid()::text then raise exception 'Only assigned reviewer may start review';end if;
 end if;
 if new.module='tasks' and changed and new.status='Done' and exists(select 1 from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module='reviews' and r.data->>'work_id'=new.id::text and r.status<>'Dismissed') then
  if not exists(select 1 from public.records r where r.org_id=new.org_id and r.module='reviews' and r.data->>'work_id'=new.id::text and r.status='Approved') or exists(select 1 from public.records r where r.org_id=new.org_id and r.module='reviews' and r.data->>'work_id'=new.id::text and r.status in ('Submitted','In Review','Changes Requested')) then raise exception 'Code review must be approved before completion';end if;
 end if;
 if new.module in ('testcases','testruns') then
  x:=public.eng_link(new.org_id,new.project_id,d->>'plan_id',array['testplans']);
  if tg_op='INSERT' and x.status not in ('Draft','Active') or new.module='testruns' and tg_op='INSERT' and x.status<>'Active' then raise exception 'Activate the test plan before running tests';end if;
  if tg_op='UPDATE' and old.data->>'plan_id' is distinct from d->>'plan_id' then raise exception 'Test plan link is immutable';end if;
 end if;
 if new.module='testplans' and tg_op='UPDATE' and changed and not (case old.status when 'Draft' then new.status='Active' when 'Active' then new.status in ('Completed','Archived') when 'Completed' then new.status='Archived' else false end) then raise exception 'Invalid test plan transition';end if;
 if new.module='testplans' and changed and new.status='Completed' and not exists(select 1 from public.records where org_id=new.org_id and project_id=new.project_id and module='testruns' and data->>'plan_id'=new.id::text and status='Completed') then raise exception 'Complete a test run before closing the plan';end if;
 if new.module='testcases' and tg_op='UPDATE' and changed and not (case old.status when 'Draft' then new.status='Ready' when 'Ready' then new.status in ('Draft','Obsolete') else false end) then raise exception 'Invalid test case transition';end if;
 if new.module='testruns' then
  if tg_op='INSERT' and not exists(select 1 from public.records where org_id=new.org_id and project_id=new.project_id and module='testcases' and data->>'plan_id'=d->>'plan_id' and status='Ready') then raise exception 'Add at least one ready test case';end if;
  if tg_op='UPDATE' then
   if (old.data->>'build',old.data->>'environment') is distinct from (d->>'build',d->>'environment') then raise exception 'Run build and environment are locked';end if;
   if changed and not (case old.status when 'Planned' then new.status in ('In Progress','Aborted') when 'In Progress' then new.status in ('Completed','Aborted') else false end) then raise exception 'Invalid test run transition';end if;
   if changed and new.status='Completed' and exists(select 1 from public.records where org_id=new.org_id and project_id=new.project_id and module='testresults' and data->>'run_id'=new.id::text and status in ('Not Executed','Retest Required','Blocked')) then raise exception 'Complete all test results before closing the run';end if;
  end if;
 end if;
 if new.module='testresults' then
  x:=public.eng_link(new.org_id,new.project_id,d->>'run_id',array['testruns']);y:=public.eng_link(new.org_id,new.project_id,d->>'case_id',array['testcases']);
  if y.data->>'plan_id'<>x.data->>'plan_id' then raise exception 'Test case not in run plan';end if;
  if tg_op='INSERT' and pg_trigger_depth()<2 then raise exception 'Results are generated from a test run';end if;
  if tg_op='UPDATE' then
   if (old.data->>'run_id',old.data->>'case_id',old.data->>'case_version',old.data->>'snapshot') is distinct from (d->>'run_id',d->>'case_id',d->>'case_version',d->>'snapshot') then raise exception 'Test case snapshot is immutable';end if;
   if x.status<>'In Progress' and not (pg_trigger_depth()>1 and new.status='Retest Required') then raise exception 'Start the test run before recording results; completed runs are locked';end if;
   if new.status in ('Failed','Blocked','Not Applicable') and coalesce(btrim(d->>'actual'),'')='' then raise exception 'Record actual result or reason';end if;
   if new.status='Failed' and coalesce(d->>'bug_id','')='' and coalesce(btrim(d->>'no_defect'),'')='' then raise exception 'Link a defect or record a no-defect reason';end if;
  end if;
  if coalesce(d->>'bug_id','')<>'' then y:=public.eng_link(new.org_id,new.project_id,d->>'bug_id',array['bugs']);end if;
 end if;
 if new.module='bugs' then
  if coalesce(d->>'test_result_id','')<>'' then x:=public.eng_link(new.org_id,new.project_id,d->>'test_result_id',array['testresults']);end if;
  if coalesce(d->>'duplicate_id','')<>'' then x:=public.eng_link(new.org_id,new.project_id,d->>'duplicate_id',array['bugs']);if x.id=new.id then raise exception 'A bug cannot duplicate itself';end if;end if;
  if coalesce(d->>'related_work_id','')<>'' then x:=public.eng_link(new.org_id,new.project_id,d->>'related_work_id',array['tasks']);end if;
  if changed and new.status='Duplicate' and coalesce(d->>'duplicate_id','')='' then raise exception 'Link the duplicate defect';end if;
  if changed and new.status in ('Rejected','Deferred','Reopened') and coalesce(btrim(d->>'resolution'),'')='' then raise exception 'Record the triage or retest reason';end if;
  if changed and new.status='Assigned' and ro not in ('Owner','Admin','PM','Lead') and not qa then raise exception 'Triage requires manager or QA lead';end if;
 end if;
 if new.module='releaseqa' then
  x:=public.eng_link(new.org_id,new.project_id,d->>'release_id',array['release']);
  if not qa or new.owner_id<>auth.uid() or x.owner_id=auth.uid() or x.created_by=auth.uid() then raise exception 'Independent QA lead sign-off required';end if;
  if tg_op='UPDATE' and (old.status<>'Draft' or d->>'release_id'<>old.data->>'release_id') then raise exception 'QA sign-off is immutable after decision';end if;
  if tg_op='INSERT' and exists(select 1 from public.records where org_id=new.org_id and project_id=new.project_id and module='releaseqa' and data->>'release_id'=d->>'release_id' and status in ('Draft','Approved')) then raise exception 'An active QA sign-off already exists';end if;
 end if;
 if new.module='release' then
  if exists(select 1 from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module='release' and lower(btrim(r.title))=lower(btrim(new.title)) and r.id<>new.id) then raise exception 'Release version must be unique within the project';end if;
  if coalesce(d->>'run_id','')<>'' then x:=public.eng_link(new.org_id,new.project_id,d->>'run_id',array['testruns']);end if;
  if changed and new.status in ('Submitted','Approved','Deployed') then perform public.eng_gate(new.org_id,new.project_id,new.id,d);end if;
  if tg_op='UPDATE' and (old.status in ('Submitted','Approved','Deployed','Failed') or exists(select 1 from public.records where org_id=new.org_id and project_id=new.project_id and module='releaseqa' and data->>'release_id'=new.id::text and status in ('Draft','Approved'))) and (new.title,new.data-'verification') is distinct from (old.title,old.data-'verification') then raise exception 'Release details are locked after submission';end if;
 end if;
 return new;
end$$;
drop trigger if exists apwms_eng_guard on public.records;
create trigger apwms_eng_guard before insert or update on public.records for each row execute function public.eng_guard();

create or replace function public.eng_snapshot() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if auth.role() is distinct from 'authenticated' then return new;end if;
 if new.module='testruns' and tg_op='INSERT' then
  insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data)
  select new.org_id,'testresults',new.project_id,c.owner_id,new.created_by,c.title,'Not Executed',
   jsonb_build_object('run_id',new.id::text,'case_id',c.id::text,'case_version',c.version,'snapshot',c.data::text)
   from public.records c where c.org_id=new.org_id and c.project_id=new.project_id and c.module='testcases' and c.data->>'plan_id'=new.data->>'plan_id' and c.status='Ready';
 elsif new.module='releaseqa' and tg_op='UPDATE' and new.status='Approved' and old.status='Draft' then
  perform public.eng_gate(new.org_id,new.project_id,(new.data->>'release_id')::uuid,(select r.data from public.records r where r.org_id=new.org_id and r.id::text=new.data->>'release_id'));
 elsif new.module='bugs' and tg_op='INSERT' and coalesce(new.data->>'test_result_id','')<>'' then
  update public.records set data=data||jsonb_build_object('bug_id',new.id::text),version=version+1,updated_at=now() where org_id=new.org_id and project_id=new.project_id and module='testresults' and id::text=new.data->>'test_result_id' and coalesce(data->>'bug_id','')='' and exists(select 1 from public.records rr where rr.id::text=public.records.data->>'run_id' and rr.module='testruns' and rr.status='In Progress');
 elsif new.module='bugs' and tg_op='UPDATE' and old.status is distinct from new.status and new.status='Ready for Retest' then
  update public.records set status='Retest Required',version=version+1,updated_at=now() where org_id=new.org_id and project_id=new.project_id and module='testresults' and (data->>'bug_id'=new.id::text or id::text=new.data->>'test_result_id') and status='Failed' and exists(select 1 from public.records rr where rr.id::text=public.records.data->>'run_id' and rr.module='testruns' and rr.status='In Progress');
 end if;
 return new;
end$$;
drop trigger if exists apwms_eng_snapshot on public.records;
create trigger apwms_eng_snapshot after insert or update on public.records for each row execute function public.eng_snapshot();
commit;

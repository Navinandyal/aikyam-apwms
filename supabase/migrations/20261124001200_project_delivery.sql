-- APWMS project delivery: apply AFTER upgrade_v10.sql (V11 had no schema migration).
-- Additive, transactional. Existing UUIDs, accounts, project memberships and work history retained.
begin;
create or replace function public.apwms_delivery_manager(o uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.memberships where org_id=o and user_id=auth.uid() and active
  and (role in ('Owner','Admin','PM','Lead') or (role='QA' and (role_code='QAL' or qa_lead))));
$$;
revoke all on function public.apwms_delivery_manager(uuid) from public,anon;
grant execute on function public.apwms_delivery_manager(uuid) to authenticated;

-- Explicit project membership is the only delivery scope for PM/lead/employee. Organization-wide
-- administrators, HR and auditors retain their existing governed read scope. A suspended user never has access.
create or replace function public.project_access(o uuid,p uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select public.my_role(o) is not null and p is not null and (
 public.my_role(o) in ('Owner','Admin','HR','Auditor') or exists(
 select 1 from public.project_members where org_id=o and project_id=p and user_id=auth.uid()));
$$;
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
 if perm in ('M','MA') then return true; end if;
 if perm in ('E','EA') then return ro='Lead' or r.owner_id=auth.uid() or r.created_by=auth.uid() or (ro='QA' and r.module in ('bugs','testing')); end if;
 return false; end$$;

-- Employee Management and project team use this common, guarded RPC.
-- Owners/Admins can assign any active employee; PMs may grant access within their scoped employee directory.
-- Leads manage work inside the team, not membership grants. Reject removing the owner or unfinished work.
create or replace function public.set_project_member(p_org uuid,p_project uuid,p_user uuid,p_add boolean) returns void
language plpgsql security definer set search_path='' as $$
declare actor text:=public.my_role(p_org); pr public.records; target public.memberships; changed int;
begin
 if coalesce(actor,'') not in ('Owner','Admin','PM') or p_add is null then raise exception 'Project membership administration is forbidden';end if;
 perform pg_advisory_xact_lock(hashtext(p_org::text));
 select * into pr from public.records where org_id=p_org and id=p_project and module='projects' for update;
 if not found or not public.project_access(p_org,p_project) then raise exception 'Project not found or inaccessible';end if;
 select * into target from public.memberships where org_id=p_org and user_id=p_user;
 if not found or (actor='PM' and not public.org_member_scope(p_org,p_user)) then raise exception 'Invalid or inaccessible employee';end if;
 if p_add then
  if not target.active or target.role='Auditor' then raise exception 'Select an active employee or authorized client';end if;
  insert into public.project_members(org_id,project_id,user_id) values(p_org,p_project,p_user) on conflict do nothing;
 else
  if pr.owner_id=p_user then raise exception 'Transfer project ownership before removing its manager';end if;
  if exists(select 1 from public.records where org_id=p_org and project_id=p_project and owner_id=p_user
   and module not in ('daily','time') and status not in ('Done','Closed','Completed','Cancelled','Rejected','Approved','Passed','Deployed','Duplicate','Skipped')) then
   raise exception 'Reassign unfinished work before removing this employee';
  end if;
  delete from public.project_members where org_id=p_org and project_id=p_project and user_id=p_user;
 end if;
 get diagnostics changed=row_count;
 if changed>0 then
  insert into public.audit_log(org_id,actor_id,action,module,record_id,project_id)
   values(p_org,auth.uid(),case when p_add then 'ADD_MEMBER' else 'REMOVE_MEMBER' end,'projects',p_user,p_project);
  insert into public.notifications(org_id,user_id,record_id,message) values(p_org,p_user,p_project,
   case when p_add then 'You have been assigned to a project' else 'A project assignment has been removed' end);
 end if;
end$$;

-- Work-item type option is appended idempotently, preserving all existing options and field metadata.
update public.module_config mc set fields=(
 select jsonb_agg(case when f.value->>'key'='type' and not (f.value->'options' ? 'Daily Task')
  then jsonb_set(f.value,'{options}',(f.value->'options')||'["Daily Task"]'::jsonb) else f.value end order by f.ord)
 from jsonb_array_elements(mc.fields) with ordinality f(value,ord)) where module='tasks';

create or replace function public.apwms_planning_guard_v9() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if auth.role() is distinct from 'authenticated' or new.module not in ('projects','phases','requirements','sprints') then return new;end if;
 if TG_OP='UPDATE' then if (new.title,new.data,new.owner_id,new.status) is not distinct from (old.title,old.data,old.owner_id,old.status) then return new;end if;end if;
 perform pg_advisory_xact_lock(hashtext(new.org_id::text));
 if new.module='projects' then
  if length(btrim(new.title)) not between 3 and 200 then raise exception 'Project name must be 3–200 characters';end if;
  if TG_OP='INSERT' then
   if coalesce(new.data->>'category','')='' or coalesce(new.data->>'engagement','')='' or coalesce(new.data->>'priority','')='' then raise exception 'Project category, type and priority are required';end if;
   if not exists(select 1 from public.memberships where org_id=new.org_id and user_id=new.owner_id and active and (role in ('Owner','Admin','PM','Lead') or (role='QA' and (role_code='QAL' or qa_lead)))) then raise exception 'Select an active project manager';end if;
  elsif new.owner_id is distinct from old.owner_id then
   if not exists(select 1 from public.memberships where org_id=new.org_id and user_id=new.owner_id and active and (role in ('Owner','Admin','PM','Lead') or (role='QA' and (role_code='QAL' or qa_lead)))) then raise exception 'Select an active project manager';end if;
   if not exists(select 1 from public.project_members where org_id=new.org_id and project_id=new.id and user_id=new.owner_id) then raise exception 'Add the new manager to the project team before changing ownership';end if;
  end if;
  if new.data->>'category'='Client projects' and coalesce(btrim(new.data->>'client'),'')='' then raise exception 'Client organization required';end if;
 else
  if new.status<>'Cancelled' and exists(select 1 from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module=new.module and r.id<>new.id and r.status<>'Cancelled' and lower(btrim(r.title))=lower(btrim(new.title))) then raise exception 'Duplicate name in this project';end if;
  if new.module='phases' and coalesce((new.data->>'weight')::numeric,0)+(select coalesce(sum((r.data->>'weight')::numeric),0) from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module='phases' and r.id<>new.id and r.status<>'Cancelled')>100 then raise exception 'Total phase weights cannot exceed 100%%';end if;
  if new.module='sprints' and new.status<>'Cancelled' and exists(select 1 from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module='sprints' and r.id<>new.id and r.status<>'Cancelled' and r.data->>'start'<=new.data->>'due' and r.data->>'due'>=new.data->>'start') then raise exception 'Sprint dates overlap an existing iteration';end if;
 end if;return new;
end$$;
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
  if p_module='projects' then
   if not public.apwms_delivery_manager(p_org) then raise exception 'Project creation forbidden';end if;
   if ro not in ('Owner','Admin') and p_owner<>auth.uid() then raise exception 'Create with yourself as manager; transfer ownership to an assigned manager afterwards';end if;
  end if;
  if not public.can_write(r) then raise exception 'Create forbidden';end if;
  if p_status<>initial then raise exception 'New records must start in %',initial;end if;
  if ro not in ('Owner','Admin','PM','Lead','HR') and p_owner<>auth.uid() and p_module<>'bugs' and not (p_module in ('tasks','projects','phases','requirements','sprints') and public.apwms_delivery_manager(p_org)) then raise exception 'Cannot assign other users';end if;
 else
  select * into old from public.records where org_id=p_org and id=p_id and module=p_module for update;
  if not found or not public.can_read(old) then raise exception 'Not found';end if;
  if old.version<>p_version then raise exception 'Record changed; reload before saving';end if;
  r.id:=old.id;r.created_by:=old.created_by;
  if old.project_id is distinct from p_project or old.owner_id is distinct from p_owner then
   if (ro not in ('Owner','Admin','PM','Lead') and not (p_module in ('tasks','projects','phases','requirements','sprints') and public.apwms_delivery_manager(p_org))) or p_module in ('daily','time','leave','performance') then raise exception 'Reassignment forbidden';end if;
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

-- Compatible optional hierarchy: Initiative → Epic → Feature → Story → Task → Subtask.
-- A daily task can belong to a story, feature, epic or task; it always has a work date.
-- Other existing work types and pre-migration hierarchy remain readable.
create or replace function public.apwms_parent_ok(child text,parent text) returns boolean language sql immutable set search_path='' as $$
 select case child when 'Initiative' then false when 'Epic' then coalesce(parent='Initiative',false)
 when 'Feature' then coalesce(parent='Epic',false) when 'Story' then coalesce(parent in ('Feature','Epic'),false)
 when 'Task' then coalesce(parent in ('Story','Feature','Epic'),false)
 when 'Daily Task' then coalesce(parent in ('Story','Feature','Epic','Task'),false)
 when 'Subtask' then coalesce(parent in ('Task','Daily Task','Story'),false) else true end;
$$;
create or replace function public.apwms_work_hierarchy_v12() returns trigger language plpgsql security definer set search_path='' as $$
declare pt text; hierarchy_changed boolean; type_changed boolean;
begin
 if new.module<>'tasks' or auth.role() is distinct from 'authenticated' then return new; end if;
 if new.data->>'type'='Daily Task' and nullif(new.data->>'due','') is null then raise exception 'Daily task work date required';end if;
 hierarchy_changed:=TG_OP='INSERT';type_changed:=false;
 if TG_OP='UPDATE' then
  type_changed:=new.data->>'type' is distinct from old.data->>'type';
  hierarchy_changed:=type_changed or new.parent_id is distinct from old.parent_id;
 end if;
 if hierarchy_changed and new.parent_id is not null then
  select data->>'type' into pt from public.records where org_id=new.org_id and id=new.parent_id and project_id=new.project_id and module='tasks';
  if not found or not public.apwms_parent_ok(new.data->>'type',pt) then raise exception 'Select a compatible parent in this project';end if;
 end if;
 if type_changed and exists(select 1 from public.records c where c.org_id=new.org_id and c.parent_id=new.id and not public.apwms_parent_ok(c.data->>'type',new.data->>'type')) then
  raise exception 'Change child work item types before changing this parent type';
 end if;
 return new;
end$$;
revoke all on function public.apwms_parent_ok(text,text),public.apwms_work_hierarchy_v12() from public,anon,authenticated;
drop trigger if exists apwms_work_hierarchy_v12 on public.records;
create trigger apwms_work_hierarchy_v12 before insert or update on public.records for each row execute function public.apwms_work_hierarchy_v12();
commit;

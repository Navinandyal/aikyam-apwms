-- V12 guided hierarchy and story execution. Apply AFTER upgrade_v12_workflow.sql.
-- Additive, existing records and historical capacity are preserved.
begin;
alter table public.records add column if not exists assigned_at timestamptz;
update public.module_config mc set fields=(select jsonb_agg(case when f->>'key'='capacity' then f||'{"required":false}'::jsonb when f->>'key'='due' then f||'{"label":"ETA / end date"}'::jsonb else f end order by ord) from jsonb_array_elements(mc.fields) with ordinality as x(f,ord)) where module='sprints';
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
 when 'bugs' then array['severity','priority','environment','repro','actual','expected'] when 'release' then array['environment','due','gate','rollback']
 when 'documents' then array['category','version','url'] when 'collaboration' then array['type','message'] when 'performance' then array['cycle','goal'] else array[]::text[] end;
 foreach k in array required_keys loop if coalesce(btrim(new.data->>k),'')='' then raise exception 'Required field: %',k;end if;end loop;
 for fld in select jsonb_array_elements(fields) from public.module_config where module=new.module loop
   k:=fld->>'key';v:=new.data->>k;if v is null then continue;end if;
   if fld->>'type' in ('text','textarea') and (length(btrim(v))<1 or length(btrim(v))>case when fld->>'type'='textarea' then 20000 else 500 end) then raise exception 'Invalid text length: %',k;end if;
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

-- Strict chain for new records and repairs; existing nonconforming records can still be edited.
create or replace function public.apwms_parent_ok(child text,parent text) returns boolean language sql immutable set search_path='' as $$
 select case child when 'Feature' then parent='Epic' when 'Story' then parent='Feature' when 'Bug' then parent='Feature' when 'Task' then parent in ('Story','Bug') else false end;
$$;
create or replace function public.apwms_valid_branch(o uuid,p uuid,k text,parent uuid) returns boolean language plpgsql stable security definer set search_path='' as $$
declare q public.records; pt text; steps integer:=0;
begin
 if p is null then return false; end if;
 loop
  if k='Epic' then return parent is null;end if;
  if parent is null or steps>=4 then return false;end if;
  select * into q from public.records where org_id=o and project_id=p and id=parent and module in ('tasks','bugs');
  if not found then return false;end if;
  pt:=case when q.module='bugs' then 'Bug' else q.data->>'type' end;
  if not coalesce(public.apwms_parent_ok(k,pt),false) then return false;end if;
  k:=pt;parent:=q.parent_id;steps:=steps+1;
 end loop;
end$$;
create or replace function public.apwms_work_hierarchy_v12() returns trigger language plpgsql security definer set search_path='' as $$
declare k text; hierarchy_changed boolean; sprint_changed boolean;
begin
 if new.module not in ('tasks','bugs') then return new;end if;
 -- Track future assignments accurately without guessing dates for legacy rows.
 if tg_op='INSERT' then new.assigned_at:=now();
 elsif new.owner_id is distinct from old.owner_id then new.assigned_at:=now();
 else new.assigned_at:=old.assigned_at;end if;
 if auth.role() is distinct from 'authenticated' then return new;end if;
 k:=case when new.module='bugs' then 'Bug' else new.data->>'type' end;
 hierarchy_changed:=tg_op='INSERT';sprint_changed:=tg_op='INSERT' and new.sprint_id is not null;
 if tg_op='UPDATE' then
  if new.data->>'type' is distinct from old.data->>'type' then raise exception 'Work item type cannot change';end if;
  hierarchy_changed:=new.parent_id is distinct from old.parent_id;
  sprint_changed:=new.sprint_id is distinct from old.sprint_id;
 end if;
 if new.data->>'type'='Daily Task' and nullif(new.data->>'due','') is null then raise exception 'Daily task work date required';end if;
 if hierarchy_changed and not public.apwms_valid_branch(new.org_id,new.project_id,k,new.parent_id) then
  raise exception 'Select a compatible parent: Epic > Feature > Story or Bug > Task';
 end if;
 if sprint_changed then
  if k<>'Epic' and new.sprint_id is not null then raise exception 'Attach the epic to a sprint instead';end if;
  if not (public.apwms_delivery_manager(new.org_id) or exists(select 1 from public.memberships where org_id=new.org_id and user_id=auth.uid() and role_code='SM' and active)) then raise exception 'Sprint planning requires manager authority';end if;
  if new.sprint_id is not null and not exists(select 1 from public.records where org_id=new.org_id and project_id=new.project_id and id=new.sprint_id and module='sprints' and status not in ('Completed','Cancelled')) then raise exception 'Select an open sprint in this project';end if;
 end if;
 return new;
end$$;
revoke all on function public.apwms_parent_ok(text,text),public.apwms_valid_branch(uuid,uuid,text,uuid),public.apwms_work_hierarchy_v12() from public,anon,authenticated;
drop trigger if exists apwms_work_hierarchy_v12 on public.records;
create trigger apwms_work_hierarchy_v12 before insert or update on public.records for each row execute function public.apwms_work_hierarchy_v12();
commit;

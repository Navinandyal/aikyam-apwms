-- APWMS V7: conditional form validation and work calendar guards. Apply after V6. No data deletion.
begin;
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
 when 'requirements' then array['type','priority','criteria'] when 'tasks' then array['type','priority'] when 'sprints' then array['start','due','goal','capacity']
 when 'daily' then array['date','minutes','description','plan'] when 'time' then array['type','date'] when 'leave' then array['type','start','due','half']
 when 'development' then array['discipline','description'] when 'reviews' then array['url'] when 'testing' then array['type','steps','expected']
 when 'bugs' then array['severity','priority','environment','repro','actual','expected'] when 'release' then array['environment','due','gate','rollback']
 when 'documents' then array['category','version','url'] when 'collaboration' then array['type','message'] when 'performance' then array['cycle','goal'] else array[]::text[] end;
 foreach k in array required_keys loop if coalesce(btrim(new.data->>k),'')='' then raise exception 'Required field: %',k;end if;end loop;
 for fld in select jsonb_array_elements(fields) from public.module_config where module=new.module loop
   k:=fld->>'key';v:=new.data->>k;if v is null or v='' then continue;end if;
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
  if new.data->>'type'='Timesheet' and (coalesce(new.data->>'checkin','')<>'' or coalesce(new.data->>'checkout','')<>'' or coalesce(new.data->>'attendance','')<>'') then raise exception 'Attendance fields are not valid for a timesheet';end if;
  if new.data->>'type'='Attendance' and coalesce(new.data->>'minutes','')<>'' then raise exception 'Use a timesheet to record worked minutes';end if;
  if new.data->>'type'='Timesheet' and coalesce((new.data->>'minutes')::numeric,0) not between 1 and 1440 then raise exception 'Logged minutes must be 1–1440';end if;
  if new.data->>'type'='Attendance' then
   if coalesce(new.data->>'attendance','')='' then raise exception 'Attendance status required';end if;
   if new.data->>'attendance'='Present' and (coalesce(new.data->>'checkin','')='' or coalesce(new.data->>'checkout','')='') then raise exception 'Check-in and check-out required';end if;
   if coalesce(new.data->>'checkin','')<>'' and coalesce(new.data->>'checkout','')<>'' and (new.data->>'checkout')::time <= (new.data->>'checkin')::time then raise exception 'Check-out must follow check-in';end if;
  end if;
 end if;
 if new.module='leave' and new.data->>'half'<>'Full day' and new.data->>'start'<>new.data->>'due' then raise exception 'Half-day leave must be on a single date';end if;
 if new.module='testing' and new.status in ('Passed','Failed') and coalesce(btrim(new.data->>'actual'),'')='' then raise exception 'Actual result required';end if;
 if new.module='bugs' and new.status in ('Fixed','Retested','Closed') and coalesce(btrim(new.data->>'resolution'),'')='' then raise exception 'Fix or retest evidence required';end if;
 return new;
end$$;
revoke all on function public.apwms_validate_record_v6() from public,anon,authenticated;
drop trigger if exists apwms_record_validate_v6 on public.records;
create trigger apwms_record_validate_v6 before insert or update on public.records for each row execute function public.apwms_validate_record_v6();

-- Validate only the modified configuration; old archived data is not rewritten.
create or replace function public.apwms_validate_schedule_v7() returns trigger language plpgsql set search_path='' as $$
declare days text; mins numeric; entries text[]; item text;
begin
 if TG_TABLE_NAME='org_policies' then
  if new.key<>'working' then return new; end if;
  days:=new.value->>'days'; mins:=(new.value->>'minutes')::numeric;
 else
  if new.kind='work_calendar' then days:=new.details->>'days';mins:=(new.details->>'minutes')::numeric;
  elsif new.kind='holiday_calendar' then
   if coalesce(new.details->>'dates','')='' then return new;end if;
   entries:=string_to_array(new.details->>'dates',',');
   if cardinality(entries)<>(select count(distinct btrim(x)) from unnest(entries) x) then raise exception 'Holiday dates must be unique';end if;
   foreach item in array entries loop
    if btrim(item) !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' or to_char(btrim(item)::date,'YYYY-MM-DD')<>btrim(item) then raise exception 'Invalid holiday date';end if;
   end loop;
   return new;
  elsif new.kind='designation' then
   if length(coalesce(new.details->>'level',''))>80 then raise exception 'Designation level is too long';end if;return new;
  else return new;end if;
 end if;
 if days is null or days !~ '^[1-7](,[1-7])*$' then raise exception 'Select at least one valid weekday';end if;
 entries:=string_to_array(days,',');
 if cardinality(entries)<>(select count(distinct x) from unnest(entries) x) then raise exception 'Working days must be unique';end if;
 if mins is null or mins<>trunc(mins) or mins not between 1 and 1440 then raise exception 'Daily working time must be 1–1440 whole minutes';end if;
 return new;
end$$;
revoke all on function public.apwms_validate_schedule_v7() from public,anon,authenticated;
drop trigger if exists apwms_unit_schedule_v7 on public.org_units;
create trigger apwms_unit_schedule_v7 before insert or update of details,kind on public.org_units for each row execute function public.apwms_validate_schedule_v7();
drop trigger if exists apwms_policy_schedule_v7 on public.org_policies;
create trigger apwms_policy_schedule_v7 before insert or update of value,key on public.org_policies for each row execute function public.apwms_validate_schedule_v7();

commit;

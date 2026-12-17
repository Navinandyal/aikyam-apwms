-- V6: validate record writes at the database boundary. Existing rows are not rewritten.
-- Run only after V5, preferably on a restored staging copy first.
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
revoke all on function public.apwms_validate_record_v6() from public,anon,authenticated;
drop trigger if exists apwms_record_validate_v6 on public.records;
create trigger apwms_record_validate_v6 before insert or update on public.records for each row execute function public.apwms_validate_record_v6();
-- Validate certificates added/changed without rejecting or rewriting existing historical rows.
create or replace function public.apwms_validate_cert_v6() returns trigger language plpgsql set search_path='' as $$begin
 if new.issued is not null and new.expires is not null and new.expires<new.issued then raise exception 'Certification expiry must not precede issue';end if;
 return new;end$$;
revoke all on function public.apwms_validate_cert_v6() from public,anon,authenticated;
drop trigger if exists apwms_cert_validate_v6 on public.org_certifications;
create trigger apwms_cert_validate_v6 before insert or update on public.org_certifications for each row execute function public.apwms_validate_cert_v6();
commit;

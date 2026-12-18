-- V12 maintenance: persistent attendance and organization company profile.
-- Apply after upgrade_v12_guided_execution.sql. No data reset.
begin;
-- Remove only the historic maximum-duration constraint; keep chronology and all other constraints.
do $$declare c record;begin
 for c in select conname from pg_constraint where conrelid='public.workforce_attendance'::regclass and contype='c' and pg_get_constraintdef(oid) ilike '%check_out%' and pg_get_constraintdef(oid) ilike '%24:%' loop
  execute format('alter table public.workforce_attendance drop constraint %I',c.conname);
 end loop;
 -- PostgreSQL may render the interval literal as '24 hours' instead of '24:00:00'.
 for c in select conname from pg_constraint where conrelid='public.workforce_attendance'::regclass and contype='c' and pg_get_constraintdef(oid) ilike '%check_out%' and pg_get_constraintdef(oid) ilike '%24 hours%' loop
  execute format('alter table public.workforce_attendance drop constraint %I',c.conname);
 end loop;
 if not exists(select 1 from pg_constraint where conrelid='public.workforce_attendance'::regclass and conname='workforce_attendance_chronology') then
  alter table public.workforce_attendance add constraint workforce_attendance_chronology check(check_out is null or (check_in is not null and check_out>=check_in));
 end if;
end$$;
create or replace function public.wf_clock(o uuid,operation text,mode text,label text,g jsonb default null) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();d date;atime timestamptz:=clock_timestamp();rec public.workforce_attendance;geo jsonb;begin
 if coalesce(public.my_role(o),'') in ('','Client','Auditor') then raise exception 'Forbidden';end if;
 if operation is null or mode is null or operation not in ('in','out') or mode not in ('Office','Remote','Client site','Travel') or length(coalesce(label,''))>150 then raise exception 'Invalid attendance input';end if;
 d:=(atime at time zone public.wf_timezone(o,u))::date;geo:=public.wf_geo(o,g);
 perform pg_advisory_xact_lock(hashtext(o::text||u::text||'workforce'));
 atime:=clock_timestamp();d:=(atime at time zone public.wf_timezone(o,u))::date;
 select * into rec from public.workforce_attendance where org_id=o and user_id=u and check_in is not null and check_out is null order by work_date desc limit 1 for update;
 if operation='in' then
  if found then raise exception 'You already have an open check-in. Check out or request a correction first';end if;
  if exists(select 1 from public.workforce_attendance where org_id=o and user_id=u and work_date=d) then raise exception 'Attendance already recorded for today';end if;
  if exists(select 1 from public.workforce_leaves l where l.org_id=o and l.user_id=u and l.status='Approved' and l.day_type='Full day' and d=any(l.covered_days)) then raise exception 'Approved full-day leave exists; ask HR to correct it before checking in';end if;
  insert into public.workforce_attendance(org_id,user_id,work_date,status,work_mode,location_label,check_in,check_in_location) values(o,u,d,case when exists(select 1 from public.workforce_leaves l where l.org_id=o and l.user_id=u and l.status='Approved' and l.day_type<>'Full day' and d=any(l.covered_days)) then 'Half Day' else 'Present' end,mode,coalesce(btrim(label),''),atime,geo) returning * into rec;
 else
  if not found then raise exception 'No open check-in';end if;
  if atime<rec.check_in then raise exception 'Check-in timestamp is in the future. Contact HR';end if;
  update public.workforce_attendance set check_out=atime,check_out_location=geo,updated_at=atime where id=rec.id;
 end if;
 perform public.org_audit(o,case operation when 'in' then 'CHECK_IN' else 'CHECK_OUT' end,'time',rec.id,jsonb_build_object('requires_review',operation='out' and atime-rec.check_in>interval '24 hours'));end$$;
create or replace function public.wf_correct(o uuid,u uuid,d date,s text,mode text,label text,ci timestamptz,co timestamptz,why text) returns void language plpgsql security definer set search_path='' as $$declare i uuid;begin
 if not public.wf_approver(o,u) or not exists(select 1 from public.memberships where org_id=o and user_id=u and active and role not in ('Client','Auditor')) then raise exception 'Forbidden';end if;
 if s is null or mode is null or d is null or d>(now() at time zone public.wf_timezone(o,u))::date or s not in ('Present','Half Day','Absent','On Leave','Holiday','Weekly Off') or mode not in ('Office','Remote','Client site','Travel') or length(btrim(coalesce(why,''))) not between 3 and 1000 or length(coalesce(label,''))>150 then raise exception 'Valid date, status and correction reason required';end if;
 if (co is not null and (ci is null or co<ci)) or (ci is not null and (ci at time zone public.wf_timezone(o,u))::date<>d) or ci>now() or co>now() or (s not in ('Present','Half Day') and (ci is not null or co is not null)) then raise exception 'Invalid check-in or check-out time';end if;
 perform pg_advisory_xact_lock(hashtext(o::text||u::text||'workforce'));
 if s in ('Present','Half Day') and exists(select 1 from public.workforce_leaves l where l.org_id=o and l.user_id=u and l.status='Approved' and l.day_type='Full day' and d=any(l.covered_days)) then raise exception 'Approved full-day leave exists for this date';end if;
 if ci is not null and co is null and exists(select 1 from public.workforce_attendance where org_id=o and user_id=u and work_date<>d and check_in is not null and check_out is null) then raise exception 'Another check-in is still open';end if;
 insert into public.workforce_attendance(org_id,user_id,work_date,status,work_mode,location_label,check_in,check_out,source,correction_reason) values(o,u,d,s,mode,coalesce(label,''),ci,co,'manager_recorded',btrim(why))
 on conflict(org_id,user_id,work_date) do update set status=excluded.status,work_mode=excluded.work_mode,location_label=excluded.location_label,check_in=excluded.check_in,check_out=excluded.check_out,source=excluded.source,correction_reason=excluded.correction_reason,check_in_location=null,check_out_location=null,updated_at=now() returning id into i;
 perform public.org_audit(o,'ATTENDANCE_CORRECTION','time',i,jsonb_build_object('status',s));insert into public.notifications(org_id,user_id,message) values(o,u,'Your attendance for '||d::text||' was corrected.');end$$;
create or replace function public.wf_snapshot(o uuid,d date) returns jsonb language plpgsql stable security definer set search_path='' as $$declare a date;b date;yr date;v_role text:=public.my_role(o);result jsonb;begin
 if coalesce(v_role,'') in ('','Client') or d is null or d<date '2000-01-01' or d>date '2100-12-31' then raise exception 'Forbidden or invalid date';end if;
 a:=date_trunc('month',d)::date;b:=(a+interval '1 month')::date-1;yr:=date_trunc('year',d)::date;
 with visible as (select m.* from public.memberships m where m.org_id=o and m.active and m.role not in ('Client','Auditor') and public.wf_scope(o,m.user_id)),
 days as (select v.user_id,g.day::date AS day,public.wf_calendar(o,v.user_id,g.day::date) AS calendar from visible v cross join generate_series(a::timestamp,b::timestamp,interval '1 day') AS g(day)),
 joined as (select x.user_id,x.day,case when l.day_type='Full day' then 'On Leave' when t.id is not null and t.status in ('Present','Half Day') and l.day_type is not null and l.day_type<>'Full day' then 'Half Day' when t.id is not null then t.status when l.day_type is not null then 'Half Day Leave' when x.calendar<>'Working' then x.calendar when x.day>(now() at time zone public.wf_timezone(o,x.user_id))::date then 'Upcoming' else 'Not recorded' end status,t.check_in,t.check_out,t.work_mode,t.location_label,t.source,t.id,
 case when x.user_id=auth.uid() or v_role='HR' then t.check_in_location end check_in_location,case when x.user_id=auth.uid() or v_role='HR' then t.check_out_location end check_out_location,
 case when x.user_id=auth.uid() or public.wf_approver(o,x.user_id) then t.correction_reason end correction_reason,
 case when t.check_in is not null and t.check_out is not null then floor(extract(epoch from t.check_out-t.check_in)/60)::int end minutes
 from days x left join public.workforce_attendance t on t.org_id=o and t.user_id=x.user_id and t.work_date=x.day left join lateral(select day_type from public.workforce_leaves where org_id=o and user_id=x.user_id and status='Approved' and x.day=any(covered_days) limit 1) l on true),
 leave_rows as (select l.id,l.user_id,l.leave_type,l.start_date,l.end_date,l.day_type,l.working_days,l.covered_days,l.status,l.created_at,l.decided_at,case when l.user_id=auth.uid() or v_role='HR' or public.wf_approver(o,l.user_id) then l.reason end reason,case when l.user_id=auth.uid() or v_role='HR' or public.wf_approver(o,l.user_id) then l.decision_note end decision_note,public.wf_approver(o,l.user_id) can_review
 from public.workforce_leaves l join visible v on v.user_id=l.user_id where l.org_id=o and (l.end_date>=yr and l.start_date<yr+interval '1 year' or l.status='Pending'))
 select jsonb_build_object('server_now',now(),'today',(now() at time zone public.wf_timezone(o,auth.uid()))::date,'timezone',public.wf_timezone(o,auth.uid()),'location_enabled',coalesce((select location_enabled from public.workforce_settings where org_id=o),false),
 'members',coalesce((select jsonb_agg(jsonb_build_object('user_id',v.user_id,'name',v.name,'employee_number',v.employee_number,'department',v.department,'designation',v.designation,'manager_id',v.manager_id,'timezone',public.wf_timezone(o,v.user_id),'can_review',public.wf_approver(o,v.user_id)) order by v.name) from visible v),'[]'::jsonb),
 'attendance',coalesce((select jsonb_agg(to_jsonb(j) order by j.day,j.user_id) from joined j),'[]'::jsonb),
 'leaves',coalesce((select jsonb_agg(to_jsonb(l) order by l.created_at desc) from leave_rows l),'[]'::jsonb),
 'today_record',(select jsonb_build_object('id',id,'day',work_date,'check_in',check_in,'check_out',check_out) from public.workforce_attendance where org_id=o and user_id=auth.uid() and work_date=(now() at time zone public.wf_timezone(o,auth.uid()))::date),
 'last_checkin',(select jsonb_build_object('id',id,'day',work_date,'check_in',check_in,'check_out',check_out) from public.workforce_attendance where org_id=o and user_id=auth.uid() and check_in is not null order by check_in desc limit 1),
 'open_checkin',(select jsonb_build_object('id',id,'day',work_date,'check_in',check_in,'work_mode',work_mode,'location_label',location_label) from public.workforce_attendance where org_id=o and user_id=auth.uid() and check_in is not null and check_out is null order by work_date desc limit 1),
 'taken',coalesce((select jsonb_object_agg(z.user_id,z.days) from (select v.user_id,coalesce(sum(case when l.day_type='Full day' then 1 else 0.5 end),0) days from visible v join public.workforce_leaves l on l.org_id=o and l.user_id=v.user_id and l.status='Approved' join lateral unnest(l.covered_days) g(day) on g.day>=yr and g.day<(yr+interval '1 year')::date and g.day<=(now() at time zone public.wf_timezone(o,v.user_id))::date group by v.user_id) z),'{}'::jsonb)) into result;return result;end$$;
alter table public.organizations add column if not exists company_profile jsonb not null default '{}'::jsonb;
-- Company contact information is organization-visible, not private employee/HR data.
create or replace function public.org_save_company_profile(o uuid,n text,t text,s text,d jsonb) returns void language plpgsql security definer set search_path='' as $$
declare k text;v jsonb;lim int;
begin
 if coalesce(public.my_role(o),'') not in ('Owner','Admin') then raise exception 'Forbidden';end if;
 if n is null or length(btrim(n)) not between 2 and 150 or s is null or s !~ '^[a-z0-9][a-z0-9-]{2,63}$' or t is null or jsonb_typeof(d) is distinct from 'object' or octet_length(d::text)>12000 then raise exception 'Invalid company profile';end if;
 for k,v in select key,value from jsonb_each(d) loop
  lim:=case k when 'legal_name' then 150 when 'industry' then 100 when 'website' then 300 when 'email' then 254 when 'phone' then 40 when 'address' then 500 when 'city' then 100 when 'state' then 100 when 'country' then 100 when 'about' then 1500 else 0 end;
  if lim=0 or jsonb_typeof(v)<>'string' or length(v#>>'{}')>lim then raise exception 'Invalid company profile field: %',k;end if;
 end loop;
 if coalesce(d->>'website','')<>'' and (d->>'website' !~* '^https?://[^[:space:]/@]+[^[:space:]]*$' or d->>'website' ~* '^https?://[^/]*@') then raise exception 'Invalid website URL';end if;
 if coalesce(d->>'email','')<>'' and d->>'email' !~* '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then raise exception 'Invalid company email';end if;
 perform public.org_save_identity(o,n,t,s);
 update public.organizations set company_profile=d where id=o;
 perform public.org_audit(o,'COMPANY_PROFILE_UPDATED','organization',o);
end$$;
revoke all on function public.org_save_company_profile(uuid,text,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.org_save_company_profile(uuid,text,text,text,jsonb) to authenticated;
commit;

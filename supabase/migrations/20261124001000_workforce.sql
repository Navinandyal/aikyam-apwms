-- V10: additive workforce workspace. Existing records are retained as legacy history.
begin;
create table if not exists public.workforce_settings(org_id uuid primary key references public.organizations(id), location_enabled boolean not null default false);
create table if not exists public.workforce_attendance(
 id uuid primary key default gen_random_uuid(),org_id uuid not null,user_id uuid not null,work_date date not null,
 status text not null check(status in ('Present','Half Day','Absent','On Leave','Holiday','Weekly Off')),
 work_mode text not null check(work_mode in ('Office','Remote','Client site','Travel')), location_label text not null default '',
 check_in timestamptz,check_out timestamptz,check_in_location jsonb,check_out_location jsonb,
 source text not null default 'self_declared' check(source in ('self_declared','manager_recorded')),
 correction_reason text,updated_at timestamptz not null default now(),unique(org_id,user_id,work_date),
 foreign key(org_id,user_id) references public.memberships(org_id,user_id),
 check(check_out is null or (check_in is not null and check_out>=check_in and check_out<=check_in+interval '24 hours')));
create table if not exists public.workforce_leaves(
 id uuid primary key default gen_random_uuid(),org_id uuid not null,user_id uuid not null,
 leave_type text not null check(leave_type in ('Casual','Sick','Earned','Unpaid','Compensatory','Other')),
 start_date date not null,end_date date not null,day_type text not null check(day_type in ('Full day','First half','Second half')),
 working_days numeric(7,2) not null check(working_days>0),covered_days date[] not null check(cardinality(covered_days)>0),reason text not null check(length(btrim(reason)) between 1 and 2000),
 status text not null default 'Pending' check(status in ('Pending','Approved','Rejected','Cancelled')),
 decided_by uuid,decision_note text,created_at timestamptz not null default now(),decided_at timestamptz,
 foreign key(org_id,user_id) references public.memberships(org_id,user_id), foreign key(org_id,decided_by) references public.memberships(org_id,user_id),
 check(end_date>=start_date and end_date-start_date<=365),check(day_type='Full day' or start_date=end_date));
create index if not exists workforce_attendance_date_idx on public.workforce_attendance(org_id,work_date);
create index if not exists workforce_leaves_member_idx on public.workforce_leaves(org_id,user_id,start_date,end_date);
alter table public.workforce_settings enable row level security;
alter table public.workforce_attendance enable row level security;
alter table public.workforce_leaves enable row level security;
-- No direct table access: RPCs enforce scope, mask private notes and locations.
revoke all on public.workforce_settings,public.workforce_attendance,public.workforce_leaves from public,anon,authenticated;
create or replace function public.wf_scope(o uuid,u uuid) returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(public.my_role(o),'') not in ('','Client') and (u=auth.uid() or public.my_role(o) in ('Owner','Admin','HR','Auditor') or public.is_manager(o,u))
$$;
create or replace function public.wf_approver(o uuid,u uuid) returns boolean language sql stable security definer set search_path='' as $$
 select u<>auth.uid() and coalesce(public.my_role(o),'') not in ('','Client','Auditor') and (public.is_manager(o,u) or public.my_role(o)='HR' or (public.my_role(o) in ('Owner','Admin') and not exists(select 1 from public.memberships m join public.memberships a on a.org_id=m.org_id and a.user_id=m.manager_id and a.active where m.org_id=o and m.user_id=u and a.role not in ('Client','Auditor'))))
$$;
create or replace function public.wf_calendar(o uuid,u uuid,d date) returns text language sql stable security definer set search_path='' as $$
 select case when d::text=any(string_to_array(coalesce(h.details->>'dates',''),',')) then 'Holiday'
 when extract(isodow from d)::int::text<>all(string_to_array(coalesce(w.details->>'days',p.value->>'days','1,2,3,4,5'),',')) then 'Weekly Off' else 'Working' end
 from public.memberships m left join public.org_units w on w.org_id=m.org_id and w.id=m.work_calendar_id and w.kind='work_calendar'
 left join public.org_units h on h.org_id=m.org_id and h.id=m.holiday_calendar_id and h.kind='holiday_calendar'
 left join public.org_policies p on p.org_id=m.org_id and p.key='working' where m.org_id=o and m.user_id=u
$$;
create or replace function public.wf_timezone(o uuid,u uuid) returns text language sql stable security definer set search_path='' as $$
 select coalesce(nullif(w.details->>'timezone',''),a.timezone,'Asia/Kolkata') from public.memberships m join public.organizations a on a.id=m.org_id left join public.org_units w on w.org_id=m.org_id and w.id=m.work_calendar_id where m.org_id=o and m.user_id=u
$$;
create or replace function public.wf_geo(o uuid,g jsonb) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare lat numeric; lon numeric; acc numeric;begin
 if g is null or g='null'::jsonb then return null;end if;
 if not coalesce((select location_enabled from public.workforce_settings where org_id=o),false) then raise exception 'Location capture is disabled';end if;
 if jsonb_typeof(g)<>'object' or not (g ? 'lat' and g ? 'lon' and g ? 'accuracy') then raise exception 'Invalid location';end if;
 lat:=(g->>'lat')::numeric;lon:=(g->>'lon')::numeric;acc:=(g->>'accuracy')::numeric;
 if lat is null or lon is null or acc is null or lat not between -90 and 90 or lon not between -180 and 180 or acc not between 0 and 100000 then raise exception 'Invalid location';end if;
 return jsonb_build_object('lat',round(lat,3),'lon',round(lon,3),'accuracy',ceil(acc));end$$;
create or replace function public.wf_location_policy(o uuid,enabled boolean) returns void language plpgsql security definer set search_path='' as $$begin
 if coalesce(public.my_role(o),'') not in ('Owner','Admin') or enabled is null then raise exception 'Forbidden';end if;
 insert into public.workforce_settings values(o,enabled) on conflict(org_id) do update set location_enabled=excluded.location_enabled;
 perform public.org_audit(o,'ATTENDANCE_LOCATION_POLICY','time',null,jsonb_build_object('enabled',enabled));end$$;
create or replace function public.wf_clock(o uuid,operation text,mode text,label text,g jsonb default null) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();d date;atime timestamptz:=clock_timestamp();rec public.workforce_attendance;geo jsonb;begin
 if coalesce(public.my_role(o),'') in ('','Client','Auditor') then raise exception 'Forbidden';end if;
 if operation is null or mode is null or operation not in ('in','out') or mode not in ('Office','Remote','Client site','Travel') or length(coalesce(label,''))>150 then raise exception 'Invalid attendance input';end if;
 d:=(atime at time zone public.wf_timezone(o,u))::date;geo:=public.wf_geo(o,g);
 perform pg_advisory_xact_lock(hashtext(o::text||u::text||'workforce'));
 select * into rec from public.workforce_attendance where org_id=o and user_id=u and check_in is not null and check_out is null order by work_date desc limit 1 for update;
 if operation='in' then
  if found then raise exception 'You already have an open check-in. Check out or request a correction first';end if;
  if exists(select 1 from public.workforce_attendance where org_id=o and user_id=u and work_date=d) then raise exception 'Attendance already recorded for today';end if;
  if exists(select 1 from public.workforce_leaves l where l.org_id=o and l.user_id=u and l.status='Approved' and l.day_type='Full day' and d=any(l.covered_days)) then raise exception 'Approved full-day leave exists; ask HR to correct it before checking in';end if;
  insert into public.workforce_attendance(org_id,user_id,work_date,status,work_mode,location_label,check_in,check_in_location) values(o,u,d,case when exists(select 1 from public.workforce_leaves l where l.org_id=o and l.user_id=u and l.status='Approved' and l.day_type<>'Full day' and d=any(l.covered_days)) then 'Half Day' else 'Present' end,mode,coalesce(btrim(label),''),atime,geo) returning * into rec;
 else
  if not found then raise exception 'No open check-in';end if;
  if atime>rec.check_in+interval '24 hours' then raise exception 'Check-in is over 24 hours old. Ask your manager or HR for a correction';end if;
  update public.workforce_attendance set check_out=atime,check_out_location=geo,updated_at=atime where id=rec.id;
 end if;
 perform public.org_audit(o,case operation when 'in' then 'CHECK_IN' else 'CHECK_OUT' end,'time',rec.id);end$$;
create or replace function public.wf_correct(o uuid,u uuid,d date,s text,mode text,label text,ci timestamptz,co timestamptz,why text) returns void language plpgsql security definer set search_path='' as $$declare i uuid;begin
 if not public.wf_approver(o,u) or not exists(select 1 from public.memberships where org_id=o and user_id=u and active and role not in ('Client','Auditor')) then raise exception 'Forbidden';end if;
 if s is null or mode is null or d is null or d>(now() at time zone public.wf_timezone(o,u))::date or s not in ('Present','Half Day','Absent','On Leave','Holiday','Weekly Off') or mode not in ('Office','Remote','Client site','Travel') or length(btrim(coalesce(why,''))) not between 3 and 1000 or length(coalesce(label,''))>150 then raise exception 'Valid date, status and correction reason required';end if;
 if (co is not null and (ci is null or co<ci or co>ci+interval '24 hours')) or (ci is not null and (ci at time zone public.wf_timezone(o,u))::date<>d) or ci>now() or co>now() or (s not in ('Present','Half Day') and (ci is not null or co is not null)) then raise exception 'Invalid check-in or check-out time';end if;
 perform pg_advisory_xact_lock(hashtext(o::text||u::text||'workforce'));
 if s in ('Present','Half Day') and exists(select 1 from public.workforce_leaves l where l.org_id=o and l.user_id=u and l.status='Approved' and l.day_type='Full day' and d=any(l.covered_days)) then raise exception 'Approved full-day leave exists for this date';end if;
 if ci is not null and co is null and exists(select 1 from public.workforce_attendance where org_id=o and user_id=u and work_date<>d and check_in is not null and check_out is null) then raise exception 'Another check-in is still open';end if;
 insert into public.workforce_attendance(org_id,user_id,work_date,status,work_mode,location_label,check_in,check_out,source,correction_reason) values(o,u,d,s,mode,coalesce(label,''),ci,co,'manager_recorded',btrim(why))
 on conflict(org_id,user_id,work_date) do update set status=excluded.status,work_mode=excluded.work_mode,location_label=excluded.location_label,check_in=excluded.check_in,check_out=excluded.check_out,source=excluded.source,correction_reason=excluded.correction_reason,check_in_location=null,check_out_location=null,updated_at=now() returning id into i;
 perform public.org_audit(o,'ATTENDANCE_CORRECTION','time',i,jsonb_build_object('status',s));insert into public.notifications(org_id,user_id,message) values(o,u,'Your attendance for '||d::text||' was corrected.');end$$;
create or replace function public.wf_apply_leave(o uuid,t text,f date,l date,h text,why text) returns uuid language plpgsql security definer set search_path='' as $$declare u uuid:=auth.uid();n numeric;covered date[];i uuid;mgr uuid;begin
 if coalesce(public.my_role(o),'') in ('','Client','Auditor') then raise exception 'Forbidden';end if;
 if t is null or h is null or t not in ('Casual','Sick','Earned','Unpaid','Compensatory','Other') or f is null or l is null or l<f or l-f>365 or h not in ('Full day','First half','Second half') or (h<>'Full day' and f<>l) or length(btrim(coalesce(why,''))) not between 1 and 2000 then raise exception 'Invalid leave request';end if;
 perform pg_advisory_xact_lock(hashtext(o::text||u::text||'workforce'));
 if exists(select 1 from public.workforce_leaves where org_id=o and user_id=u and status in ('Pending','Approved') and start_date<=l and end_date>=f) then raise exception 'Leave overlaps an existing pending or approved request';end if;
 if exists(select 1 from public.records r where r.org_id=o and r.owner_id=u and r.module='leave' and r.status in ('Submitted','Approved') and r.data->>'start'<=l::text and r.data->>'due'>=f::text) then raise exception 'Leave overlaps a legacy request; contact HR';end if;
 select coalesce(array_agg(g.d::date order by g.d),'{}'::date[]) into covered from generate_series(f::timestamp,l::timestamp,interval '1 day') g(d) where public.wf_calendar(o,u,g.d::date)='Working';n:=cardinality(covered);if h<>'Full day' then n:=n/2;end if;if n<=0 then raise exception 'Select at least one working day';end if;
 insert into public.workforce_leaves(org_id,user_id,leave_type,start_date,end_date,day_type,working_days,covered_days,reason) values(o,u,t,f,l,h,n,covered,btrim(why)) returning id into i;
 select manager_id into mgr from public.memberships where org_id=o and user_id=u;
 insert into public.notifications(org_id,user_id,message) select o,m.user_id,'New leave request awaits your review' from public.memberships m where m.org_id=o and m.active and m.user_id<>u and (m.user_id=mgr or m.role='HR' or (m.role in ('Owner','Admin') and not exists(select 1 from public.memberships a where a.org_id=o and a.user_id=mgr and a.active and a.role not in ('Client','Auditor'))));
 perform public.org_audit(o,'LEAVE_SUBMITTED','leave',i);return i;end$$;
create or replace function public.wf_decide_leave(o uuid,i uuid,s text,n text default '') returns void language plpgsql security definer set search_path='' as $$declare r public.workforce_leaves;begin
 if coalesce(public.my_role(o),'') in ('','Client','Auditor') then raise exception 'Forbidden';end if;
 select * into r from public.workforce_leaves where org_id=o and id=i; if not found then raise exception 'Request unavailable';end if;
 perform pg_advisory_xact_lock(hashtext(o::text||r.user_id::text||'workforce'));
 select * into r from public.workforce_leaves where org_id=o and id=i for update;
 if s is null then raise exception 'Invalid decision';end if;
 if s='Cancelled' then if r.user_id<>auth.uid() or r.status<>'Pending' then raise exception 'Only your own pending request can be cancelled';end if;
 elsif s in ('Approved','Rejected') then if r.status<>'Pending' or not public.wf_approver(o,r.user_id) then raise exception 'No approval permission or request already decided';end if;
  if s='Rejected' and length(btrim(coalesce(n,'')))<3 then raise exception 'Rejection reason required';end if;
  if s='Approved' and r.day_type='Full day' and exists(select 1 from public.workforce_attendance where org_id=o and user_id=r.user_id and work_date=any(r.covered_days) and status in ('Present','Half Day')) then raise exception 'Attendance exists for these dates; reconcile attendance before approving full-day leave';end if;
 else raise exception 'Invalid decision';end if;
 if length(coalesce(n,''))>1000 then raise exception 'Decision note too long';end if;
 update public.workforce_leaves set status=s,decided_by=auth.uid(),decision_note=nullif(btrim(n),''),decided_at=now() where id=i;
 perform public.org_audit(o,'LEAVE_'||upper(s),'leave',i);if s<>'Cancelled' then insert into public.notifications(org_id,user_id,message) values(o,r.user_id,'Your leave request was '||lower(s));end if;end$$;
-- Calendar entries are scoped per member and only expose location to self/HR. No direct table grants.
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
 select jsonb_build_object('today',(now() at time zone public.wf_timezone(o,auth.uid()))::date,'timezone',public.wf_timezone(o,auth.uid()),'location_enabled',coalesce((select location_enabled from public.workforce_settings where org_id=o),false),
 'members',coalesce((select jsonb_agg(jsonb_build_object('user_id',v.user_id,'name',v.name,'employee_number',v.employee_number,'department',v.department,'designation',v.designation,'manager_id',v.manager_id,'timezone',public.wf_timezone(o,v.user_id),'can_review',public.wf_approver(o,v.user_id)) order by v.name) from visible v),'[]'::jsonb),
 'attendance',coalesce((select jsonb_agg(to_jsonb(j) order by j.day,j.user_id) from joined j),'[]'::jsonb),
 'leaves',coalesce((select jsonb_agg(to_jsonb(l) order by l.created_at desc) from leave_rows l),'[]'::jsonb),
 'open_checkin',(select jsonb_build_object('day',work_date,'check_in',check_in) from public.workforce_attendance where org_id=o and user_id=auth.uid() and check_in is not null and check_out is null order by work_date desc limit 1),
 'taken',coalesce((select jsonb_object_agg(z.user_id,z.days) from (select v.user_id,coalesce(sum(case when l.day_type='Full day' then 1 else 0.5 end),0) days from visible v join public.workforce_leaves l on l.org_id=o and l.user_id=v.user_id and l.status='Approved' join lateral unnest(l.covered_days) g(day) on g.day>=yr and g.day<(yr+interval '1 year')::date and g.day<=(now() at time zone public.wf_timezone(o,v.user_id))::date group by v.user_id) z),'{}'::jsonb)) into result;return result;end$$;
revoke all on function public.wf_scope(uuid,uuid),public.wf_approver(uuid,uuid),public.wf_calendar(uuid,uuid,date),public.wf_timezone(uuid,uuid),public.wf_geo(uuid,jsonb),public.wf_location_policy(uuid,boolean),public.wf_clock(uuid,text,text,text,jsonb),public.wf_correct(uuid,uuid,date,text,text,text,timestamptz,timestamptz,text),public.wf_apply_leave(uuid,text,date,date,text,text),public.wf_decide_leave(uuid,uuid,text,text),public.wf_snapshot(uuid,date) from public,anon,authenticated;
grant execute on function public.wf_location_policy(uuid,boolean),public.wf_clock(uuid,text,text,text,jsonb),public.wf_correct(uuid,uuid,date,text,text,text,timestamptz,timestamptz,text),public.wf_apply_leave(uuid,text,date,date,text,text),public.wf_decide_leave(uuid,uuid,text,text),public.wf_snapshot(uuid,date) to authenticated;
commit;

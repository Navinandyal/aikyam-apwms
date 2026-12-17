-- Add planning fields and server-side guards; does not rewrite or delete prior records.
begin;
update public.module_config set fields=fields||'[{"key":"category","label":"Project category","type":"select","options":["Internal projects","Client projects","SaaS product development","Mobile application development","Web application development","AI/ML development","Research and development","Maintenance projects","Support and enhancement projects"],"required":false},{"key":"engagement","label":"Project type","type":"select","options":["Internal initiative","Fixed scope","Time and materials","Retainer / support","Product development"],"required":false},{"key":"priority","label":"Priority","type":"select","options":["Medium","Low","High","Critical"],"required":false},{"key":"client","label":"Client organization","type":"text","options":[],"required":false}]'::jsonb where module='projects' and not exists(select 1 from jsonb_array_elements(fields) f where f->>'key'='category');
create or replace function public.apwms_planning_guard_v9() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if auth.role() is distinct from 'authenticated' or new.module not in ('projects','phases','requirements','sprints') then return new;end if;
 if TG_OP='UPDATE' then if (new.title,new.data,new.owner_id,new.status) is not distinct from (old.title,old.data,old.owner_id,old.status) then return new;end if;end if;
 perform pg_advisory_xact_lock(hashtext(new.org_id::text));
 if new.module='projects' then
  if length(btrim(new.title)) not between 3 and 200 then raise exception 'Project name must be 3–200 characters';end if;
  if TG_OP='INSERT' then
   if coalesce(new.data->>'category','')='' or coalesce(new.data->>'engagement','')='' or coalesce(new.data->>'priority','')='' then raise exception 'Project category, type and priority are required';end if;
   if not exists(select 1 from public.memberships where org_id=new.org_id and user_id=new.owner_id and active and role in ('Owner','Admin','PM')) then raise exception 'Select an active project manager';end if;
  elsif new.owner_id is distinct from old.owner_id then
   if not exists(select 1 from public.memberships where org_id=new.org_id and user_id=new.owner_id and active and role in ('Owner','Admin','PM')) then raise exception 'Select an active project manager';end if;
   if not exists(select 1 from public.project_members where org_id=new.org_id and project_id=new.id and user_id=new.owner_id) then raise exception 'Add the new manager to the project team before changing ownership';end if;
  end if;
  if new.data->>'category'='Client projects' and coalesce(btrim(new.data->>'client'),'')='' then raise exception 'Client organization required';end if;
 else
  if new.status<>'Cancelled' and exists(select 1 from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module=new.module and r.id<>new.id and r.status<>'Cancelled' and lower(btrim(r.title))=lower(btrim(new.title))) then raise exception 'Duplicate name in this project';end if;
  if new.module='phases' and coalesce((new.data->>'weight')::numeric,0)+(select coalesce(sum((r.data->>'weight')::numeric),0) from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module='phases' and r.id<>new.id and r.status<>'Cancelled')>100 then raise exception 'Total phase weights cannot exceed 100%%';end if;
  if new.module='sprints' and new.status<>'Cancelled' and exists(select 1 from public.records r where r.org_id=new.org_id and r.project_id=new.project_id and r.module='sprints' and r.id<>new.id and r.status<>'Cancelled' and r.data->>'start'<=new.data->>'due' and r.data->>'due'>=new.data->>'start') then raise exception 'Sprint dates overlap an existing iteration';end if;
 end if;return new;
end$$;
revoke all on function public.apwms_planning_guard_v9() from public,anon,authenticated;
drop trigger if exists apwms_planning_guard_v9 on public.records;
create trigger apwms_planning_guard_v9 before insert or update on public.records for each row execute function public.apwms_planning_guard_v9();
commit;

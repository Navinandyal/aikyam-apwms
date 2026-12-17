-- V4: demo-only provisioning RPC. No authenticated or anonymous user can execute it.
begin;
create or replace function public.apwms_provision_demo(batch uuid, accounts jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare o uuid:=batch; a jsonb; u uuid; c text; own uuid; lead uuid; pm uuid; p uuid; dep uuid; des uuid; team uuid; wc uuid; hc uuid; loc uuid; skill uuid; wanted text[]:=array['OW','AD','HR','PM','SM','TL','DEV','QAL','QAE','UX','EMP','GST','AUD'];
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Service role required'; end if;
 if jsonb_typeof(accounts)<>'array' or jsonb_array_length(accounts)<>13 then raise exception 'Exactly 13 demo accounts required';end if;
 if (select count(distinct x->>'code') from jsonb_array_elements(accounts)x)<>13 or (select count(distinct x->>'id') from jsonb_array_elements(accounts)x)<>13 then raise exception 'Duplicate role or user';end if;
 perform pg_advisory_xact_lock(hashtext(batch::text));
 if exists(select 1 from public.organizations where id=o) then raise exception 'Demo batch already exists';end if;
 for a in select value from jsonb_array_elements(accounts) loop
  u:=(a->>'id')::uuid;c:=a->>'code';
  if not coalesce(c=any(wanted),false) or not exists(select 1 from auth.users where id=u and raw_app_meta_data->>'apwms_demo_batch'=batch::text and raw_app_meta_data->>'apwms_demo_role'=c and email_confirmed_at is not null) or exists(select 1 from public.memberships where user_id=u) then raise exception 'Invalid or already used demo identity';end if;
 end loop;
 insert into public.organizations(id,name,slug,plan) values(o,'AIKYAM · DEMO WORKSPACE','demo-'||replace(batch::text,'-',''),'Demo only');
 select (x->>'id')::uuid into own from jsonb_array_elements(accounts)x where x->>'code'='OW';
 select (x->>'id')::uuid into lead from jsonb_array_elements(accounts)x where x->>'code'='TL';
 select (x->>'id')::uuid into pm from jsonb_array_elements(accounts)x where x->>'code'='PM';
 insert into public.org_units(org_id,kind,name) values(o,'department','Engineering') returning id into dep;
 insert into public.org_units(org_id,kind,name,details) values(o,'work_calendar','Standard work week','{"days":"1,2,3,4,5","minutes":480,"timezone":"Asia/Kolkata"}') returning id into wc;
 insert into public.org_units(org_id,kind,name,details) values(o,'holiday_calendar','Demo holiday calendar','{"dates":""}') returning id into hc;
 insert into public.org_units(org_id,kind,name) values(o,'location','Solapur office (demo)') returning id into loc;
 insert into public.org_units(org_id,kind,name,details) values(o,'skill','React','{"category":"framework"}') returning id into skill;
 for a in select value from jsonb_array_elements(accounts) loop
  u:=(a->>'id')::uuid;c:=a->>'code';
  insert into public.org_units(org_id,kind,name) values(o,'designation','Demo '||c) returning id into des;
  insert into public.memberships(org_id,user_id,name,role,role_code,qa_lead,department_id,department,designation_id,designation,employee_number,work_calendar_id,holiday_calendar_id,location_id) values(o,u,'Demo '||c,public.org_role_base(c),c,c='QAL',case when c in ('GST','AUD') then null else dep end,case when c in ('GST','AUD') then '' else 'Engineering' end,des,'Demo '||c,'DEMO-'||c,wc,hc,loc);
 end loop;
 update public.memberships set manager_id=case when role_code in ('DEV','QAE','UX','EMP') then lead else own end where org_id=o and role_code not in ('OW','GST','AUD');
 insert into public.org_units(org_id,kind,name,lead_id) values(o,'team','Demo delivery team',lead) returning id into team;
 insert into public.org_team_members(org_id,team_id,user_id,allocation) select o,team,user_id,50 from public.memberships where org_id=o and role_code in ('TL','DEV','QAL','QAE','UX','EMP','SM');
 insert into public.org_employee_skills(org_id,user_id,skill_id,proficiency,years) select o,user_id,skill,3,2 from public.memberships where org_id=o and role_code='DEV';
 insert into public.records(org_id,module,owner_id,created_by,title,status,data,shared) values(o,'projects',pm,own,'Demo customer portal','Active',jsonb_build_object('key','DEMO','methodology','Hybrid','scope','Synthetic demo records only','start',current_date::text,'due',(current_date+30)::text),true) returning id into p;
 insert into public.project_members(org_id,project_id,user_id) select o,p,user_id from public.memberships where org_id=o and role_code in ('PM','SM','TL','DEV','QAL','QAE','UX','EMP','GST');
 insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) select o,'tasks',p,user_id,own,'Demo task for '||role_code,'To Do','{"type":"Task","priority":"Medium","estimate":120}' from public.memberships where org_id=o and role_code in ('DEV','QAE','UX','EMP','TL','SM');
 insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'phases',p,pm,own,'Development','In Progress',jsonb_build_object('weight',100,'progress',40,'start',current_date::text,'due',(current_date+30)::text));
 insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'sprints',p,pm,own,'Demo sprint','Active',jsonb_build_object('start',current_date::text,'due',(current_date+14)::text,'goal','Role-based UAT','capacity',2400));
 insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) select o,'testing',p,user_id,own,'Verify access restrictions','Not Executed','{"type":"Functional","environment":"QA","steps":"Open restricted record and verify denial","expected":"Only permitted records visible"}' from public.memberships where org_id=o and role_code='QAE';
 insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data,shared) values(o,'tasks',p,pm,own,'Shared customer milestone','Done','{"type":"Milestone","priority":"Medium"}',true);
 insert into public.audit_log(org_id,actor_id,action,module,detail) values(o,own,'DEMO_SEED','organization','{"synthetic":true}');
 return o;
end$$;
revoke all on function public.apwms_provision_demo(uuid,jsonb) from public,anon,authenticated;
grant execute on function public.apwms_provision_demo(uuid,jsonb) to service_role;
-- Realtime refresh for organization records with existing RLS policies; no private profile or invite payloads.
do $$declare t text;begin if exists(select 1 from pg_publication where pubname='supabase_realtime') then foreach t in array array['org_units','org_team_members','org_policies','org_employee_skills','org_certifications','org_skill_proposals'] loop if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then execute format('alter publication supabase_realtime add table public.%I',t);end if;end loop;end if;end$$;
commit;

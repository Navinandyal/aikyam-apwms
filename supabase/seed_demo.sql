-- OPTIONAL: run only on a disposable demo tenant after creating its owner.
-- Change the UUID to the ID of that tenant (public.organizations table).
-- This is administrative fixture setup, not application writes.
begin;
do $$
declare o uuid:='00000000-0000-0000-0000-000000000000'; u uuid; p uuid; sp uuid; ep uuid; i int; names text[]:=array['APWMS Platform','SIF Guru','VEGA','GreetSync']; keys text[]:=array['APWMS','SIF','VEGA','GREET']; phase text; w int; j int;
begin
 select user_id into u from public.memberships where org_id=o and role='Owner' and active;
 if u is null then raise exception 'Replace placeholder UUID with a demo organization ID';end if;
 if exists(select 1 from public.records where org_id=o) then raise exception 'Demo seed requires an empty tenant';end if;
 for i in 1..4 loop
  insert into public.records(org_id,module,owner_id,created_by,title,status,data) values(o,'projects',u,u,names[i],'Active',jsonb_build_object('key',keys[i],'methodology','Hybrid','scope','Synthetic demonstration project — not real operational data')) returning id into p;
  insert into public.project_members values(o,p,u);
  insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'sprints',p,u,u,'Sprint 01','Active',jsonb_build_object('start',current_date::text,'due',(current_date+14)::text,'capacity',2400,'goal','Demonstration iteration')) returning id into sp;
  insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'sprints',p,u,u,'Sprint 02','Planning',jsonb_build_object('start',(current_date+15)::text,'due',(current_date+29)::text));
  j:=0;foreach phase in array array['Initiation','Requirements','UI/UX Design','Architecture','Development','Testing & QA','Deployment','Handover','Maintenance'] loop
   j:=j+1;w:=(array[5,10,10,10,35,20,5,5,0])[j];
   insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'phases',p,u,u,phase,case when j<3 then 'Approved' when j=3 then 'In Progress' else 'Not Started' end,jsonb_build_object('weight',w,'progress',case when j<3 then 100 when j=3 then 50 else 0 end));
  end loop;
  insert into public.records(org_id,module,project_id,sprint_id,owner_id,created_by,title,status,data) values(o,'tasks',p,sp,u,u,'Workspace improvements','In Progress',jsonb_build_object('type','Epic','priority','High','estimate',600)) returning id into ep;
  insert into public.records(org_id,module,project_id,parent_id,sprint_id,owner_id,created_by,title,status,data) values(o,'tasks',p,ep,sp,u,u,'Validate project dropdown','To Do',jsonb_build_object('type','Task','priority','Medium','estimate',120,'due',(current_date+3)::text));
  insert into public.records(org_id,module,project_id,sprint_id,owner_id,created_by,title,status,data) values(o,'bugs',p,sp,u,u,'Demo: Project filter reset issue','New',jsonb_build_object('severity','Major','priority','High','environment','QA','repro','Select a project, refresh the page, check the selection.','expected','Filter is restored.','actual','Filter resets.'));
  insert into public.records(org_id,module,project_id,owner_id,created_by,title,status,data) values(o,'testing',p,u,u,'Verify role-aware navigation','Not Executed',jsonb_build_object('type','Functional','environment','QA','expected','Only authorized modules appear.'));
 end loop;
 insert into public.audit_log(org_id,actor_id,action,module,detail) values(o,u,'DEMO_SEED','organization',jsonb_build_object('synthetic',true));
end $$;
commit;

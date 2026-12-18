// Explicit integration suite: real PostgreSQL engine in PGlite; simulated Supabase auth claims.
// Does not contact a live Supabase project, SMTP, or mutate customer records.
import assert from 'node:assert/strict';
import {readFileSync,readdirSync} from 'node:fs';
const {PGlite}=await import(process.env.APWMS_PGLITE_MODULE||'@electric-sql/pglite');
const db=new PGlite();
let passed=0;
const check=(name,ok)=>{assert.ok(ok,name);console.log('PASS',name);passed++};
const reject=async(name,fn,pattern)=>{await assert.rejects(fn,pattern);console.log('PASS',name);passed++};
const uuid=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
const o=uuid(100),o2=uuid(200),ad=uuid(1),pm=uuid(2),tl=uuid(3),qa=uuid(4),emp=uuid(5),other=uuid(6),client=uuid(7),aud=uuid(8),hr=uuid(9),out=uuid(10),qe=uuid(11),inactive=uuid(12);
const run=(sql,args=[])=>db.query(sql,args);
const as=async u=>{await db.exec('reset role; set role authenticated');await run("select set_config('request.jwt.claim.sub',$1,false),set_config('request.jwt.claim.role','authenticated',false)",[u]);};
const save=async ({org=o,module='tasks',id=null,version=null,title='Sample task',project=null,owner,parent=null,sprint=null,status='New',data={type:'Task',priority:'Medium'},shared=false})=>(await run('select public.save_record($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb,$12) as id',[org,module,id,version,title,project,owner,parent,sprint,status,JSON.stringify(data),shared])).rows[0].id;
const members=(project,user,add=true,org=o)=>run('select public.set_project_member($1,$2,$3,$4)',[org,project,user,add]);
const proj=(title,key,owner)=>save({module:'projects',title,owner,status:'Planning',data:{key,methodology:'Agile',start:'2026-12-01',due:'2027-01-31',scope:'Integration fixture',category:'Internal projects',engagement:'Internal initiative',priority:'Medium'}});
const seen=async()=>new Set((await run("select id from public.records where module='projects'")).rows.map(x=>x.id));
const record=async id=>(await run('select * from public.records where id=$1',[id])).rows[0];
const update=async(r,patch={})=>save({org:r.org_id,module:r.module,id:r.id,version:r.version,title:r.title,project:r.project_id,owner:r.owner_id,parent:r.parent_id,sprint:r.sprint_id,status:r.status,data:r.data,shared:r.shared,...patch});
try{
 await db.exec(`create schema auth; create publication supabase_realtime; create role anon; create role authenticated; create role service_role;
 create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,encrypted_password text,raw_user_meta_data jsonb default '{}',raw_app_meta_data jsonb default '{}');
 create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
 create function auth.role() returns text language sql stable as $$select nullif(current_setting('request.jwt.claim.role',true),'')$$;
 grant usage on schema auth,public to authenticated,anon,service_role;grant execute on function auth.uid(),auth.role() to authenticated,anon,service_role;`);
 const base=new URL('../supabase/migrations/',import.meta.url);
 for(const f of readdirSync(base).sort()){
  await db.exec(readFileSync(new URL(f,base),'utf8'));console.log('PASS migration',f);
 }
 // Idempotent upgrade on an existing migrated database.
 await db.exec(readFileSync(new URL('../supabase/upgrade_v12.sql',import.meta.url),'utf8'));check('V12 migration can be reapplied',true);
 await db.exec(readFileSync(new URL('../supabase/upgrade_v12_workflow.sql',import.meta.url),'utf8'));check('Workflow migration can be reapplied after V12',true);
 await db.exec(readFileSync(new URL('../supabase/upgrade_v12_guided_execution.sql',import.meta.url),'utf8'));check('Guided execution migration can be reapplied',true);
 for(const [u,role,code,active] of [[ad,'Admin','AD',true],[pm,'PM','PM',true],[tl,'Lead','TL',true],[qa,'QA','QAL',true],[emp,'Employee','EMP',true],[other,'Dev','DEV',true],[client,'Client','GST',true],[aud,'Auditor','AUD',true],[hr,'HR','HR',true],[out,'Admin','AD',true],[qe,'QA','QAE',true],[inactive,'Employee','EMP',false]]){
  await run('insert into auth.users(id,email,email_confirmed_at) values($1,$2,now())',[u,code+u.slice(-2)+'@example.invalid']);
 }
 await run("insert into public.organizations(id,name,slug) values($1,'Delivery A','delivery-a'),($2,'Delivery B','delivery-b')",[o,o2]);
 for(const [u,role,code,active] of [[ad,'Admin','AD',true],[pm,'PM','PM',true],[tl,'Lead','TL',true],[qa,'QA','QAL',true],[emp,'Employee','EMP',true],[other,'Dev','DEV',true],[client,'Client','GST',true],[aud,'Auditor','AUD',true],[hr,'HR','HR',true],[out,'Admin','AD',true],[qe,'QA','QAE',true],[inactive,'Employee','EMP',false]]){
  await run('insert into public.memberships(org_id,user_id,name,role,role_code,active,qa_lead,lifecycle) values($1,$2,$3,$4,$5,$6,$7,$8)',[u===out?o2:o,u,code,role,code,active,code==='QAL',active?'active':'suspended']);
 }
 // New workforce migration: apply again to prove safe upgrade/retry.
 await db.exec("reset role");
 await db.exec(readFileSync(new URL('../supabase/upgrade_v12_attendance_company.sql',import.meta.url),'utf8'));check('Attendance/company migration is re-runnable',true);
 // Old open record reflects a missed checkout from more than 24 hours earlier.
 const old=(await run("insert into public.workforce_attendance(org_id,user_id,work_date,status,work_mode,check_in) values($1,$2,((now()-interval '49 hours') at time zone 'Asia/Kolkata')::date,'Present','Office',now()-interval '49 hours') returning id,work_date",[o,emp])).rows[0];
 await as(emp);
 const snap=async date=>(await run('select public.wf_snapshot($1,$2::date) as v',[o,date])).rows[0].v;
 const beforePunch=await snap('2025-01-01');
 check('Open check-in survives viewing a different month',(beforePunch.open_checkin?.id===old.id)&&!!beforePunch.server_now);
 await reject('Cannot check in twice while overdue',()=>run("select public.wf_clock($1,'in','Office','',null)",[o]),/already have an open/);
 await run("select public.wf_clock($1,'out','Office','',null)",[o]);
 const afterPunch=await snap(new Date(old.work_date).toISOString().slice(0,10));
 check('Employee self-checkout after >24h succeeds and stays on original day',!afterPunch.open_checkin&&afterPunch.last_checkin?.id===old.id&&Date.parse(afterPunch.last_checkin.check_out)>Date.parse(afterPunch.last_checkin.check_in));
 check('Register stores full elapsed time',afterPunch.attendance.some(r=>r.id===old.id&&r.minutes>=49*60&&!!r.check_out));
 await reject('Duplicate checkout blocked',()=>run("select public.wf_clock($1,'out','Office','',null)",[o]),/No open check-in/);
 await reject('Employee cannot directly alter attendance',()=>run("update public.workforce_attendance set check_out=now() where id=$1",[old.id]),/permission denied/);
 await run("select public.wf_clock($1,'in','Remote','Home',null)",[o]);const fresh=await snap('2025-01-01');
 check('Employee can start a new day after clearing overdue check-in',!!fresh.open_checkin&&fresh.open_checkin.id!==old.id&&!!fresh.today_record);
 await run("select public.wf_clock($1,'out','Remote','Home',null)",[o]);
 await reject('Employee cannot update company details',()=>run("select public.org_save_company_profile($1,'Company','Asia/Kolkata','delivery-a','{}')",[o]),/Forbidden/);
 await as(ad);
 const flag=(await run("select detail from public.audit_log where org_id=$1 and record_id=$2 and action='CHECK_OUT'",[o,old.id])).rows[0];
 check('Long check-out flagged in audit trail',flag?.detail?.requires_review===true);
 await run("select public.org_save_company_profile($1,'Delivery A','Asia/Kolkata','delivery-a',$2::jsonb)",[o,JSON.stringify({industry:'Technology',email:'ops@example.invalid',website:'https://example.invalid'})]);
 check('Admin company profile persists',(await run('select company_profile from public.organizations where id=$1',[o])).rows[0].company_profile.industry==='Technology');
 await reject('Reject unknown company fields',()=>run("select public.org_save_company_profile($1,'Company','Asia/Kolkata','delivery-a','{\"secret\":\"no\"}'::jsonb)",[o]),/Invalid company profile field/);
 await as(out);await reject('Cross-tenant company profile update denied',()=>run("select public.org_save_company_profile($1,'Other','Asia/Kolkata','delivery-a','{}')",[o]),/Forbidden/);
 await as(aud);await reject('Auditor cannot check in',()=>run("select public.wf_clock($1,'in','Office','',null)",[o]),/Forbidden/);
 await db.exec("reset role");
 await reject('Chronology constraint still denies checkout before check-in',()=>run("update public.workforce_attendance set check_out=check_in-interval '1 second' where id=$1",[old.id]),/check constraint/);
 await as(ad);const a=await proj('Assigned project','PROJA',pm),b=await proj('Unassigned project','PROJB',ad);
 for(const u of [tl,qa,emp,other,qe])await members(a,u);
 check('Admin sees both projects and grants project access', (await seen()).size===2);
 await reject('No inactive member grant',()=>members(a,inactive),/active employee/);
 await reject('No cross-tenant user grant',()=>members(a,out),/employee/);
 await reject('No project owner removal',()=>members(a,pm,false),/ownership/);
 await as(emp);check('Employee sees only their assigned project',(await seen()).size===1&&(await seen()).has(a));
 await reject('Employee cannot create project',()=>proj('Forbidden project','NOEMP',emp),/creation forbidden/);
 await reject('Employee cannot grant access',()=>members(a,client),/forbidden/);
 await reject('Employee cannot create unassigned-project task',()=>save({project:b,owner:emp}),/inaccessible project/);
 await reject('Employee cannot assign a task to another person',()=>save({project:a,owner:other}),/Cannot assign|Create forbidden/);
 // can_write may reject before reassignment guard; match either denial.
 await reject('Employee cannot create a planning requirement',()=>save({module:'requirements',title:'Requirement',project:a,owner:emp,status:'Draft',data:{type:'Functional',priority:'Must',criteria:'Pass'}}),/Create forbidden/);
 const epic=await save({title:'Epic',project:a,owner:emp,data:{type:'Epic',priority:'High'}});
 const feature=await save({title:'Feature',project:a,owner:emp,parent:epic,data:{type:'Feature',priority:'High'}});
 const story=await save({title:'Story',project:a,owner:emp,parent:feature,data:{type:'Story',priority:'Medium'}});
 const task=await save({title:'Task',project:a,owner:emp,parent:story});
 const daily=await save({title:'Second task',project:a,owner:emp,parent:story,data:{type:'Task',priority:'Medium',due:'2026-12-17'}});
 check('Employee creates only Epic, Feature, Story and Task hierarchy',[epic,feature,story,task,daily].every(Boolean));
 await reject('Daily Task requires work date',()=>save({project:a,owner:emp,data:{type:'Daily Task',priority:'Medium'}}),/work date required/);
 await reject('Invalid parent type rejected',()=>save({project:a,owner:emp,parent:daily,data:{type:'Feature',priority:'Medium'}}),/compatible parent/);
 const before=await record(task);await update(before,{status:'In Progress'});check('Employee updates own task',(await record(task)).status==='In Progress');
 await reject('Optimistic version protection',()=>update(before,{status:'Done'}),/Record changed/);
 await reject('Direct table writes remain forbidden',()=>run("update public.records set title='bypass' where id=$1",[task]),/permission denied/);
 await as(other);check('Coworker can read assigned-project work',!!await record(task));
 await reject('Coworker cannot edit peer task',async()=>update(await record(task),{title:'Not my task'}),/Edit forbidden/);
 await as(qe);await reject('QA engineer cannot create a project',()=>proj('No engineer project','NOQA',qe),/creation forbidden/);
 await as(pm);check('PM has assigned scope only',(await seen()).size===1&&(await seen()).has(a));
 await reject('PM cannot grant access to unassigned project',()=>members(b,emp),/inaccessible/);
 await reject('PM cannot access another organization',()=>members(a,out,true,o2),/forbidden/);
 await as(tl);check('Lead sees assigned project only',(await seen()).size===1&&(await seen()).has(a));
 const l=await proj('Lead project','LEAD',tl);check('Lead can create and owns a new project',(await seen()).has(l));
 await reject('Lead cannot grant project access',()=>members(a,client),/forbidden/);
 await update(await record(task),{owner:other,status:'Done'});check('Lead can reassign and complete team tasks',(await record(task)).owner_id===other&&(await record(task)).status==='Done');
 const sp=await save({module:'sprints',title:'Lead sprint',project:a,owner:tl,status:'Planning',data:{start:'2026-12-17',due:'2026-12-31',goal:'Deliver'}});check('Lead can plan sprints',!!sp);
 const bugData={severity:'Major',priority:'High',environment:'QA',repro:'Click the payment control',expected:'Payment succeeds',actual:'Error appears'};
 const bug=await save({module:'bugs',title:'Linked defect',project:a,owner:tl,parent:feature,data:bugData,status:'New'});
 check('Bug can be created underneath a feature',(await record(bug)).parent_id===feature);
 const fixTask=await save({project:a,owner:tl,parent:bug,title:'Fix defect',data:{type:'Task',priority:'High',estimate:40}});
 check('Task can be created underneath a bug',(await record(fixTask)).parent_id===bug);
 await reject('A feature cannot be parented to a bug',()=>save({project:a,owner:tl,parent:bug,data:{type:'Feature',priority:'Medium'}}),/compatible parent/);
 await reject('Bug cannot have a task child as parent',()=>save({module:'bugs',title:'Invalid bug',project:a,owner:tl,parent:fixTask,sprint:sp,data:bugData,status:'New'}),/compatible parent/);
 await reject('Mixed task-bug parent cycles rejected',async()=>update(await record(feature),{parent:fixTask}),/Parent cycle/);
 check('Unscheduled defects can be added to a feature backlog',!!await record(bug));
 await reject('Task cannot be created without its story or bug parent',()=>save({project:a,owner:tl}),/compatible parent/);
 await reject('Story cannot bypass the feature',()=>save({project:a,owner:tl,parent:epic,data:{type:'Story',priority:'Medium'}}),/compatible parent/);
 await reject('New child cannot attach directly to a sprint',()=>save({project:a,owner:tl,parent:story,sprint:sp}),/Attach the epic/);
 await as(emp);await reject('Employee cannot schedule own epic',async()=>update(await record(epic),{sprint:sp}),/manager authority/);
 await as(tl);await update(await record(epic),{sprint:sp});check('Lead attaches epic to a sprint',(await record(epic)).sprint_id===sp);
 check('New assignment date recorded',!!(await record(task)).assigned_at);
 const spBefore=await record(epic);await update(spBefore,{sprint:null});check('Lead can detach epic',(await record(epic)).sprint_id===null);
 await reject('Feature cannot be created as top-level work',()=>save({project:a,owner:tl,data:{type:'Feature',priority:'Medium'}}),/compatible parent/);
 await reject('Existing work item type is immutable',async()=>update(await record(epic),{data:{type:'Feature',priority:'High'}}),/type cannot change/);
 await db.exec("reset role; select set_config('request.jwt.claim.role','service_role',false);");
 const legacy=uuid(500);
 await run("insert into public.records(id,org_id,module,project_id,owner_id,created_by,title,status,data) values($1,$2,'tasks',$3,$4,$4,'Legacy orphan feature','New',$5::jsonb)",[legacy,o,a,tl,JSON.stringify({type:'Feature',priority:'Medium'})]);
 await as(tl);await update(await record(legacy),{title:'Legacy feature remains editable'});check('Legacy orphan remains editable without destructive migration',(await record(legacy)).parent_id===null);
 await update(await record(legacy),{parent:epic});check('Legacy feature can be repaired with valid epic',(await record(legacy)).parent_id===epic);


 await reject('Bug cannot skip defect workflow stages',async()=>update(await record(bug),{status:'Closed'}),/Invalid bug transition/);
 await reject('Direct cross-project bug parenting is rejected',()=>save({module:'bugs',title:'Wrong project',project:l,owner:tl,parent:feature,data:bugData,status:'New'}),/Invalid parent|Sprint must belong/);
 await as(emp);await reject('Employee cannot create a defect without bug authority',()=>save({module:'bugs',title:'Unauthorized bug',project:a,owner:emp,parent:story,sprint:sp,data:bugData,status:'New'}),/Create forbidden/);
 await as(tl);check('Linked defect and child remain visible in assigned project',!!await record(bug)&&!!await record(fixTask));

 await as(qa);check('QA lead only sees assigned project',(await seen()).size===1&&(await seen()).has(a));
 const q=await proj('QA lead project','QALEAD',qa);check('QA lead can create a project',(await seen()).has(q));
 await update(await record(daily),{owner:other,status:'Done'});check('QA lead can manage assigned-project team work',(await record(daily)).owner_id===other);
 await as(ad);await reject('Cannot revoke with unfinished work',()=>members(a,emp,false),/unfinished work/);
 for(const id of [epic,feature,story])await update(await record(id),{owner:other,status:'Done'});
 await members(a,emp,false);check('Removal preserves historical work',!!await record(epic));
 await as(emp);check('Revocation immediately blocks project and work through RLS',!(await seen()).has(a)&&!await record(task));
 await reject('Revoked user cannot create work in removed project',()=>save({project:a,owner:emp}),/inaccessible project/);
 check('Revoked user receives access-change notification',(await run("select message from public.notifications where message='A project assignment has been removed'")).rows.length===1);
 await as(out);check('Other tenant cannot read these projects',(await seen()).size===0);
 await as(inactive);check('Inactive user cannot read any project',(await seen()).size===0);
 await as(aud);check('Auditor retains org-wide read scope',(await seen()).size===4);
 await reject('Auditor cannot create tasks',()=>save({project:a,owner:aud}),/Invalid record owner|Create forbidden/);
 await as(hr);check('HR retains project metadata but not task data',(await seen()).size===4&&!await record(task));
 await as(client);check('Unassigned client sees no projects',(await seen()).size===0);
 await as(ad);const count=(await run("select count(*)::integer as n from public.audit_log where action in ('ADD_MEMBER','REMOVE_MEMBER')")).rows[0].n;check('Membership grant/revoke audit trail recorded',count===6);
 console.log('PASS',passed,'database behavior checks');
} catch(e){console.error('FAIL:',e.message);process.exitCode=1;} finally{await db.close()}

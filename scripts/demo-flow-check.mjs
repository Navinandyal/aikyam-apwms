// Runs only on the isolated demo tenant created by demo-accounts.mjs. No production keys.
import {readFileSync,existsSync} from 'node:fs';
import {loadEnvFile} from 'node:process';
import {createClient} from '@supabase/supabase-js';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
if(existsSync('.env'))loadEnvFile('.env');
const plan=JSON.parse(readFileSync('.local/demo-accounts.json','utf8'));
const url=process.env.VITE_SUPABASE_URL, key=process.env.VITE_SUPABASE_ANON_KEY;
assert.ok(plan.state==='ready'&&plan.orgId===plan.batch&&plan.url===url&&key,'Provision demo accounts first; project must match');
const o=plan.orgId, clients={};let passed=0;
const check=async(name,fn)=>{await fn();passed++;console.log('PASS '+name)};
const result=async(q)=>{const {data,error}=await q;if(error)throw Error(error.message);return data};
const denied=async(q)=>{const {error}=await q;assert.ok(error,'Expected server rejection')};
const args=(r)=>({p_org:o,p_module:r.module,p_id:r.id||null,p_version:r.version||null,p_title:r.title,p_project:r.project_id||null,p_owner:r.owner_id,p_parent:r.parent_id||null,p_sprint:r.sprint_id||null,p_status:r.status,p_data:r.data,p_shared:!!r.shared});
const rows=(c,t='records')=>result(c.from(t).select('*').eq('org_id',o));
try{
 for(const a of plan.accounts){const c=createClient(url,key,{auth:{autoRefreshToken:false,persistSession:false,detectSessionInUrl:false}});clients[a.code]=c;await check(a.code+' independent authentication and tenant membership',async()=>{const d=await result(c.auth.signInWithPassword({email:a.email,password:a.password}));assert.equal(d.user.id,a.id);const m=await result(c.from('memberships').select('role_code,active').eq('org_id',o).eq('user_id',a.id).single());assert.equal(m.role_code,a.code);assert.ok(m.active);const org=await result(c.from('organizations').select('id,plan').eq('id',o).single());assert.equal(org.plan,'Demo only')});}
 const owner=clients.OW,dev=clients.DEV,lead=clients.TL,client=clients.GST,aud=clients.AUD;const ids=Object.fromEntries(plan.accounts.map(a=>[a.code,a.id]));
 const all=await rows(owner),project=all.find(r=>r.module==='projects'&&r.data.key==='DEMO');assert.ok(project);const sprint=all.find(r=>r.module==='sprints'&&r.project_id===project.id);assert.ok(sprint);
 await check('client sees only explicitly shared records',async()=>{const r=await rows(client);assert.ok(r.length);assert.ok(r.every(x=>x.shared));assert.ok(r.every(x=>!['daily','time','leave','performance'].includes(x.module)))});
 await check('auditor and client cannot create work items',async()=>{const r={module:'tasks',title:'Forbidden check',project_id:project.id,owner_id:ids.DEV,status:'New',data:{type:'Task',priority:'Medium'}};await denied(aud.rpc('save_record',args(r)));await denied(client.rpc('save_record',args(r)))});
 await check('tenant boundary denies unknown organization',async()=>{const r=await result(dev.from('records').select('id').eq('org_id',randomUUID()));assert.deepEqual(r,[])});
 const tag=randomUUID().slice(0,8);const task={module:'tasks',title:'UAT validation '+tag,project_id:project.id,sprint_id:sprint.id,owner_id:ids.DEV,status:'New',data:{type:'Task',priority:'Medium',estimate:60}};
 await check('server rejects missing priority',()=>denied(dev.rpc('save_record',args({...task,data:{type:'Task'}}))));
 let id;await check('developer creates assigned task',async()=>{id=await result(dev.rpc('save_record',args(task)));assert.ok(id)});
 let record=await result(dev.from('records').select('*').eq('id',id).single());
 await check('developer updates task status',async()=>{await result(dev.rpc('save_record',args({...record,status:'In Progress'})));const latest=await result(dev.from('records').select('*').eq('id',id).single());assert.equal(latest.status,'In Progress');assert.ok(latest.version>record.version)});
 await check('stale version rejected',()=>denied(dev.rpc('save_record',args({...record,status:'Done'}))));
 await check('invalid daily duration denied',()=>denied(dev.rpc('save_record',args({module:'daily',title:'Invalid duration '+tag,project_id:project.id,owner_id:ids.DEV,status:'Draft',data:{date:new Date().toISOString().slice(0,10),minutes:1441,description:'Test',plan:'Test'}}))));
 const day=new Date();day.setUTCDate(day.getUTCDate()-1);const date=day.toISOString().slice(0,10);
 const d={module:'daily',title:'UAT daily '+tag,project_id:project.id,owner_id:ids.DEV,status:'Draft',data:{date,minutes:10,description:'Test assigned task',plan:'Continue tests'}};let daily;
 await check('daily draft and submission',async()=>{const i=await result(dev.rpc('save_record',args(d)));daily=await result(dev.from('records').select('*').eq('id',i).single());await result(dev.rpc('save_record',args({...daily,status:'Submitted'})));daily=await result(dev.from('records').select('*').eq('id',i).single())});
 await check('employee cannot approve own daily record',()=>denied(dev.rpc('save_record',args({...daily,status:'Approved'}))));
 await check('reporting lead approves submitted daily record',async()=>{await result(lead.rpc('save_record',args({...daily,status:'Approved'})));const r=await result(dev.from('records').select('*').eq('id',daily.id).single());assert.equal(r.status,'Approved')});
 await check('approval locks original evidence',()=>denied(dev.rpc('save_record',args({...daily,status:'Approved',data:{...daily.data,minutes:20}}))));
 await check('owner creates department; developer cannot',async()=>{const a={o,k:'department',i:null,v:null,n:'UAT Department '+tag,p:null,l:null,d:{},a:true};await denied(dev.rpc('org_save_unit',a));const i=await result(owner.rpc('org_save_unit',a));assert.ok(i)});
 console.log(`${passed} live checks passed. Synthetic UAT records retained in demo workspace.`);
}finally{await Promise.all(Object.values(clients).map(c=>c.auth.signOut({scope:'local'}).catch(()=>{})))}

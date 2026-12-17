// Trusted local administrator only. Never import this script from the frontend.
import { randomUUID, randomBytes } from 'node:crypto';
import { mkdirSync, writeFileSync, existsSync, readFileSync } from 'node:fs';
import { createClient } from '@supabase/supabase-js';
import { loadEnvFile } from 'node:process';
if (existsSync('.env')) loadEnvFile('.env');
if (existsSync('.env.demo.local')) loadEnvFile('.env.demo.local');
const roles=[['OW','Organization Owner'],['AD','Organization Administrator'],['HR','HR Manager'],['PM','Project Manager'],['SM','Scrum Master'],['TL','Team Lead'],['DEV','Developer'],['QAL','QA Lead'],['QAE','QA Engineer'],['UX','UI/UX Designer'],['EMP','Employee'],['GST','Client / Guest'],['AUD','Auditor']];
const ref=process.env.APWMS_DEMO_PROJECT_REF, url=process.env.VITE_SUPABASE_URL?.replace(/\/$/,''), key=process.env.SUPABASE_DEMO_SERVICE_ROLE_KEY;
const local=ref==='local'&&['http://127.0.0.1:54321','http://localhost:54321'].includes(url);
const dedicated=ref&&/^[a-z0-9]{20}$/.test(ref)&&url===`https://${ref}.supabase.co`;
if(!(local||dedicated)||process.env.APWMS_DEMO_CONFIRM!==`CREATE_DEMO_ONLY_${ref}`||!key) throw Error('Configure the dedicated disposable Supabase test project in .env.demo.local. Ref, URL and confirmation must agree. Never use production credentials.');
const file='.local/demo-accounts.json';if(existsSync(file))throw Error('Existing local credentials found. Keep them, or explicitly archive them outside this repository before generating another demo tenant.');
const sb=createClient(url,key,{auth:{autoRefreshToken:false,persistSession:false,detectSessionInUrl:false}});
const plan=process.argv[2]?JSON.parse(readFileSync(process.argv[2],'utf8')):null;
if(plan&&(plan.state!=='planned'||!/^([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/.test(plan.batch)||!Array.isArray(plan.accounts)||plan.accounts.length!==roles.length||new Set(plan.accounts.map(a=>a.email)).size!==roles.length||new Set(plan.accounts.map(a=>a.password)).size!==roles.length||!roles.every(([c])=>plan.accounts.filter(a=>a.code===c&&a.email===`apwms.${plan.batch.slice(0,8)}.${c.toLowerCase()}@example.invalid`&&typeof a.password==='string'&&a.password.length>=20).length===1)))throw Error('Invalid demo credential plan');
const batch=plan?.batch||randomUUID(), accounts=[];
mkdirSync('.local',{recursive:true,mode:0o700});
const save=(state,orgId=null)=>writeFileSync(file,JSON.stringify({url:process.env.VITE_SUPABASE_URL,batch,state,orgId,accounts},null,2)+'\n',{mode:0o600});
save('provisioning');
try{
 for(const [code,label] of roles){
  const planned=plan?.accounts.find(a=>a.code===code);const email=planned?.email||`apwms.${batch.slice(0,12)}.${code.toLowerCase()}@example.invalid`, password=planned?.password||randomBytes(24).toString('base64url')+'Aa1!';
  const {data,error}=await sb.auth.admin.createUser({email,password,email_confirm:true,user_metadata:{name:`Demo ${label}`},app_metadata:{apwms_demo_batch:batch,apwms_demo_role:code}});
  if(error)throw error;accounts.push({id:data.user.id,code,label,email,password});save('provisioning');console.log(`Created ${label}`);
 }
 const {data,error}=await sb.rpc('apwms_provision_demo',{batch,accounts:accounts.map(({id,code})=>({id,code}))});if(error)throw error;
 const extra=await sb.rpc('apwms_seed_studio_demo',{o:data});if(extra.error)throw extra.error;
 save('ready',data);console.log('13 real Supabase Auth accounts and isolated demo organization created. Credentials saved to .local/demo-accounts.json.');
}catch(e){save('needs-review');console.error('Provisioning failed. Partial account IDs and credentials are retained locally for manual review. No automatic deletion or retry was attempted.');console.error(e.message);process.exitCode=1;}

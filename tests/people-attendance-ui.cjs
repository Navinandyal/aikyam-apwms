// UI simulation with controlled RPC fixtures; no production reads or writes.
const path=require('node:path'),assert=require('node:assert/strict');
const {buildSync}=require('esbuild'),{JSDOM}=require('jsdom');
const cwd=path.resolve(__dirname,'..');
const bundle=buildSync({stdin:{contents:`
import React,{useState} from 'react';import {createRoot} from 'react-dom/client';import {OrgWorkspace} from './src/organization.jsx';import {WorkforceWorkspace} from './src/workforce.jsx';import {RecoveryLink} from './src/workspace.jsx';
const date=d=>d.toISOString().slice(0,10),now=new Date(),today=date(now),start=new Date(now-49*3600000),oldDay=date(start);
const org={id:'o',name:'AIKYAM AI SYSTEMS',slug:'aikyam',timezone:'UTC',company_profile:{industry:'Technology'}},me={user_id:'u',name:'Test Owner',role:'Owner',active:true,role_code:'OW',org_id:'o',timezone:'UTC',employee_number:'EMP1'};
let open={id:'att',day:oldDay,check_in:start.toISOString(),work_mode:'Office'},last={...open},checkOut=null;
let units=[{id:'skill1',kind:'skill',name:'React',active:true,details:{category:'framework'}}],skills=[],certs=[];
const q=(table)=>{const query={select:()=>query,eq:()=>query,order:()=>query,range:()=>query,then:fn=>Promise.resolve(fn({data:table==='org_units'?units:table==='org_employee_skills'?skills:table==='org_certifications'?certs:[],error:null}))};return query};
const ch={on:()=>ch,subscribe:()=>ch};
const snapshot=()=>({today,timezone:'UTC',server_now:new Date().toISOString(),open_checkin:open,last_checkin:last,today_record:null,location_enabled:false,members:[me],attendance:[{...last,user_id:'u',status:'Present',minutes:checkOut?2940:null,check_out:checkOut,source:'self_declared'}],leaves:[],taken:{}});
const sb={from:q,channel:()=>ch,removeChannel:()=>{},rpc:(name,args)=>{window.lastRPC=[name,args];let data=null;
 if(name==='wf_snapshot'){data=snapshot();const p=Promise.resolve({data,error:null});p.abortSignal=()=>p;return p;}
 if(name==='wf_clock'){checkOut=new Date().toISOString();last={...last,check_out:checkOut};open=null;}
 if(name==='org_skill'){skills=[{user_id:'u',skill_id:args.k,proficiency:args.p,years:args.y,last_used:args.d}]}
 if(name==='org_cert'){certs=[{id:'cert',user_id:'u',name:args.n,issuer:args.issuer,credential:args.credential,issued:args.issued,expires:args.expires,evidence:args.evidence}]}
 if(name==='org_save_company_profile'){org.company_profile=args.d;org.name=args.n}
 if(name==='org_list_invites_v8')data=[];
 return Promise.resolve({data,error:null});},auth:{verifyOtp:async args=>{window.verified=args;return {data:{session:{user:{id:'u'}}},error:null}}}};
function App(){const [screen,S]=useState('attendance'),[rev,R]=useState(0);return <><button onClick={()=>S('attendance')}>Attendance screen</button><button onClick={()=>S('organization')}>Org screen</button><button onClick={()=>S('employees')}>Skills screen</button><button onClick={()=>S('recover')}>Recovery screen</button>{screen==='attendance'?<WorkforceWorkspace sb={sb} org={org} me={me} records={[]} screen="attendance" go={()=>{}} refresh={async()=>{}}/>:screen==='recover'?<RecoveryLink sb={sb} token="mock-hash" onVerified={()=>{window.recoveryVerified=true}} onCancel={()=>{}}/>:<OrgWorkspace key={screen} sb={sb} org={org} me={me} members={[me]} records={[]} role="Owner" screen={screen} initialTab={screen==='employees'?'skills':'identity'} refresh={async()=>{}} loadOrgs={async()=>R(x=>x+1)}/>}</>}
createRoot(document.getElementById('root')).render(<App/>);
`,resolveDir:cwd,loader:'jsx'},bundle:true,write:false,format:'iife',loader:{'.css':'empty'},define:{'import.meta.env':'{}','process.env.NODE_ENV':'"production"'}}).outputFiles[0].text;
const dom=new JSDOM('<div id="root"></div>',{url:'https://apwms.example.invalid',runScripts:'outside-only',pretendToBeVisual:true});const w=dom.window,d=w.document;
w.matchMedia=()=>({matches:true});w.scrollTo=()=>{};w.HTMLElement.prototype.scrollIntoView=()=>{};w.HTMLDialogElement.prototype.showModal=function(){this.setAttribute('open','')};w.HTMLDialogElement.prototype.close=function(){this.removeAttribute('open')};if(!w.AbortSignal.timeout)w.AbortSignal.timeout=()=>undefined;
w.eval(bundle);
const delay=ms=>new Promise(r=>setTimeout(r,ms));const btn=(text,root=d)=>[...root.querySelectorAll('button')].find(b=>b.textContent.trim()===text);
const click=(text,root=d)=>{const el=btn(text,root);assert.ok(el,'button '+text);el.click()};
const dialog=()=>d.querySelector('dialog[open]');
const label=(text,root=dialog())=>[...root.querySelectorAll('label')].find(x=>x.querySelector('span')?.textContent===text)?.querySelector('input,select,textarea');
const set=(el,value)=>{assert.ok(el);const pro=el.tagName==='SELECT'?w.HTMLSelectElement.prototype:el.tagName==='TEXTAREA'?w.HTMLTextAreaElement.prototype:w.HTMLInputElement.prototype;Object.getOwnPropertyDescriptor(pro,'value').set.call(el,value);el.dispatchEvent(new w.Event(el.tagName==='SELECT'?'change':'input',{bubbles:true}))};
const submit=()=>dialog().querySelector('form').dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));
(async()=>{await delay(350);if(!d.querySelector('.wf-elapsed.large'))console.error(d.body.textContent);
const clock=()=>d.querySelector('.wf-elapsed.large [aria-label="Elapsed working time"]').textContent;
const first=clock();assert.match(first,/^49:/);await delay(1200);assert.notEqual(clock(),first);assert.ok(d.querySelector('.wf-review'));click('Check out');await delay(150);const frozen=clock();await delay(1150);assert.equal(clock(),frozen);assert.ok(d.querySelector('.wf-elapsed.large').textContent.includes('Completed'));console.log('PASS live overdue check-out timer advances then freezes');
click('Org screen');await delay(150);assert.ok(d.querySelector('.company-hero'));click('Edit organization');await delay(60);assert.ok(dialog());set(label('Industry'),'Software');await delay(20);submit();await delay(160);assert.equal(dialog(),null);assert.ok(d.querySelector('.company-hero').textContent.includes('Software'));console.log('PASS company details modal saves and refreshes');
click('Skills screen');await delay(150);assert.ok(!d.querySelector('dialog'));click('Add skill');await delay(60);assert.ok(dialog());set(label('Skill *'),'skill1');await delay(30);submit();await delay(150);assert.equal(dialog(),null);assert.ok(d.body.textContent.includes('React'));console.log('PASS compact skill popup saves real RPC payload');
click('Add certification');await delay(50);set(label('Certification name *'),'Cloud Engineer');set(label('Issuing organization *'),'Example issuer');await delay(30);submit();await delay(150);assert.equal(dialog(),null);assert.ok(d.querySelector('.people-cert').textContent.includes('Cloud Engineer'));console.log('PASS certification popup saves and displays credential card');
click('Recovery screen');await delay(60);assert.equal(w.recoveryVerified,undefined);click('Continue securely');await delay(60);assert.equal(w.verified.type,'recovery');assert.equal(w.verified.token_hash,'mock-hash');assert.equal(w.recoveryVerified,true);console.log('PASS recovery link requires explicit verification action');
})().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>dom.window.close());

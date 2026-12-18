import {recordType} from './delivery-access.js';
export const engineeringScreens=['development','reviews','testing','bugs','release'];
export const qaLead=m=>m?.role==='QA'&&(m.qa_lead||m.role_code==='QAL');
export const qaModules=['testplans','testcases','testruns','testresults','releaseqa'];
export function engineeringCreate(member,module){
 const r=member?.role;
 if(!member?.active||['Client','Auditor','HR'].includes(r))return false;
 if(module==='testresults')return false;
 if(module==='bugs'&&r==='Employee')return true;
 if(module==='releaseqa')return qaLead(member);
 if(module==='release'||['testplans','testruns'].includes(module))return ['Owner','Admin','PM'].includes(r)||module!=='release'&&qaLead(member);
 if(module==='testcases')return ['Owner','Admin','PM','QA'].includes(r);
 if(module==='reviews'||module==='development')return ['Owner','Admin','Lead','Dev'].includes(r);
 return null;
}
export function engineeringEdit(member,r){
 const role=member?.role,uid=member?.user_id,manage=['Owner','Admin','PM'].includes(role)||qaLead(member);
 if(r.module==='bugs'&&role==='Employee')return r.status==='New'&&r.created_by===uid;
 if(r.module==='development'&&role==='PM'||r.module==='reviews'&&role==='PM')return false;
 if(r.module==='testresults')return manage||['Dev','QA'].includes(role)&&r.owner_id===uid;
 if(r.module==='releaseqa')return qaLead(member)&&r.owner_id===uid&&r.status==='Draft';
 if(['testplans','testruns'].includes(r.module))return manage;
 if(r.module==='testcases')return manage||role==='QA'&&(r.owner_id===uid||r.created_by===uid);
 if(r.module==='release')return ['Owner','Admin','PM'].includes(role)&&!['Submitted','Rolled Back'].includes(r.status);
 if(r.module==='reviews'&&r.data?.reviewer_id===uid)return ['Owner','Admin','Lead','Dev'].includes(role)&&r.status==='Submitted';
 return null;
}
const resolved=['Retested','Closed','Rejected','Duplicate'];
export const openDefect=r=>r.module==='bugs'&&!resolved.includes(r.status)&&r.status!=='Deferred';
export const criticalDefect=r=>openDefect(r)&&['Critical','Blocker'].includes(r.data?.severity);
export const engineeringTasks=records=>records.filter(r=>r.module==='tasks'&&['Task','Daily Task','Story'].includes(recordType(r)));
export function releaseGate(release,records){
 const d=release.data||{},p=records.filter(r=>r.project_id===release.project_id);
 if(d.environment!=='Production')return [{label:'Rollback plan',pass:!!d.rollback},{label:'Delivery approval',pass:['Approved','Deployed','Failed','Rolled Back'].includes(release.status)}];
 const run=p.find(r=>r.id===d.run_id&&r.module==='testruns'),results=p.filter(r=>r.module==='testresults'&&r.data.run_id===run?.id&&r.status!=='Not Applicable');
 const completed=!!run&&run.status==='Completed'&&['QA','Testing','Staging','UAT','Production'].includes(run.data.environment);
 const passed=results.filter(r=>r.status==='Passed').length;
 const critical=results.some(r=>{try{return r.status==='Failed'&&JSON.parse(r.data.snapshot).priority==='Critical'}catch{return true}});
 return [{label:'Completed QA run',pass:completed},{label:'All tests executed',pass:results.length>0&&results.every(r=>['Passed','Failed'].includes(r.status))},{label:'Pass rate ≥ 95% · no critical failures',pass:results.length>0&&passed/results.length>=.95&&!critical},{label:'No open critical / blocker defects',pass:!p.some(r=>r.module==='bugs'&&['Critical','Blocker'].includes(r.data.severity)&&!resolved.includes(r.status))},{label:'Independent QA sign-off',pass:p.some(r=>r.module==='releaseqa'&&r.data.release_id===release.id&&r.status==='Approved')},{label:'Rollback plan',pass:!!d.rollback}];
}
export function qaMetrics(records){
 const cases=records.filter(r=>r.module==='testcases'&&r.status==='Ready'),latest=new Map();
 for(const r of records.filter(r=>r.module==='testresults').sort((a,b)=>String(a.created_at).localeCompare(String(b.created_at))))latest.set(r.data.case_id,r);
 const results=cases.map(c=>latest.get(c.id)).filter(Boolean),applicable=cases.length-results.filter(r=>r.status==='Not Applicable').length,executed=results.filter(r=>!['Not Executed','Retest Required','Not Applicable'].includes(r.status)).length,passed=results.filter(r=>r.status==='Passed').length;
 return {ready:cases.length,executed,passed,failed:results.filter(r=>r.status==='Failed').length,completion:applicable?Math.round(executed/applicable*100):0,passRate:executed?Math.round(passed/executed*100):0};
}

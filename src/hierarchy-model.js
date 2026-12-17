import {recordType} from './delivery-access.js';
export const creationTypes=['Epic','Feature','Story','Task','Bug'];
export const workLabel=t=>t==='Story'?'User story':t;
export const isWork=r=>r&&['tasks','bugs'].includes(r.module);
// All traversal is limited to already-authorized, same-project records.
export function lineage(r,records){
 const index=new Map(records.filter(isWork).map(x=>[x.id,x])),path=[r],seen=new Set([r.id]);
 let p=index.get(r.parent_id);
 while(p&&p.project_id===r.project_id&&!seen.has(p.id)){path.unshift(p);seen.add(p.id);p=index.get(p.parent_id)}
 return path;
}
export function validBranch(r,records){
 const expected={Epic:['Epic'],Feature:['Epic','Feature'],Story:['Epic','Feature','Story'],Bug:['Epic','Feature','Bug'],Task:['Epic','Feature','Story','Task']};
 const type=recordType(r),path=lineage(r,records),kinds=path.map(recordType);
 if(type==='Task'&&kinds.join('/')==='Epic/Feature/Bug/Task'&&!path[0].parent_id)return true;
 return !!expected[type]&&!path[0].parent_id&&expected[type].join('/')===kinds.join('/');
}
export function strictChildren(r,records,allowTask,allowBug){
 if(!validBranch(r,records))return [];
 const t=recordType(r);
 return t==='Epic'&&allowTask?['Feature']:t==='Feature'?[...(allowTask?['Story']:[]),...(allowBug?['Bug']:[])]:['Story','Bug'].includes(t)&&allowTask?['Task']:[];
}
export function childrenOf(r,records){return records.filter(x=>isWork(x)&&x.project_id===r.project_id&&x.parent_id===r.id)}
export function tasksUnder(r,records){return childrenOf(r,records).filter(x=>x.module==='tasks'&&['Task','Daily Task','Subtask'].includes(recordType(x)))}
export function effectiveSprint(r,records){const path=lineage(r,records);return path.find(x=>recordType(x)==='Epic')?.sprint_id||r.sprint_id||path.slice(0,-1).reverse().find(x=>x.sprint_id)?.sprint_id||''}
export function sprintItems(records,sprint){return records.filter(r=>isWork(r)&&r.project_id===sprint.project_id&&effectiveSprint(r,records)===sprint.id)}
export function storyCards(records){return records.filter(r=>isWork(r)&&['Story','Bug'].includes(recordType(r)))}
export function assignmentDate(r){if(!r.assigned_at)return 'Not recorded';const d=new Date(r.assigned_at);return Number.isNaN(d.valueOf())?'Not recorded':d.toLocaleDateString('en-IN',{day:'2-digit',month:'short',year:'numeric'})}

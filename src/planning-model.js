import {weightedProgress} from './config.js';
export const planningScreens=['portfolio','projects','phases','requirements'];
export const planningTabs=[['overview','Overview'],['phases','Phases & milestones'],['requirements','Requirements'],['tasks','Work items'],['sprints','Sprints']];
export const terminalPlanning=new Set(['Done','Closed','Completed','Approved','Cancelled','Rejected','Duplicate']);
export const projectKey=name=>String(name||'').normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toUpperCase().split(/[^A-Z0-9]+/).filter(Boolean).map((s,i,a)=>a.length>1?s.slice(0,3):s).join('').replace(/^[^A-Z]+/,'').slice(0,10);
export function projectMetrics(p,records,now=new Date().toISOString().slice(0,10)){
 const related=records.filter(r=>r.project_id===p.id), tasks=related.filter(r=>r.module==='tasks'&&r.status!=='Cancelled'&&['Story','Task','Daily Task','Subtask','Technical Debt','Research','Improvement'].includes(r.data?.type)), phases=related.filter(r=>r.module==='phases'),requirements=related.filter(r=>r.module==='requirements'),sprints=related.filter(r=>r.module==='sprints');
 return {tasks,phases,requirements,sprints,completed:tasks.filter(r=>r.status==='Done').length,blocked:tasks.filter(r=>r.status==='Blocked').length,overdue:tasks.filter(r=>r.data?.due&&r.data.due<now&&!terminalPlanning.has(r.status)).length,late:!!p.data?.due&&p.data.due<now&&!terminalPlanning.has(p.status)};
}
export function planningIssue(r,records,previous){
 const d=r.data||{},others=records.filter(x=>x.id!==r.id&&x.project_id===r.project_id&&x.module===r.module&&x.status!=='Cancelled');
 if(r.module==='projects'&&!previous&&(!d.category||!d.engagement||!d.priority))return 'Select project category, type and priority.';
 if(r.module==='projects'&&r.title.trim().length>200)return 'Project name must be at most 200 characters.';
 if(r.module==='projects'&&d.category==='Client projects'&&!d.client?.trim())return 'Enter the client organization.';
 if(r.module==='projects'&&previous&&d.key!==previous.data?.key&&records.some(x=>x.project_id===r.id&&['tasks','bugs'].includes(x.module)))return 'Project key cannot change after work items exist.';
 if(r.status!=='Cancelled'&&['phases','sprints','requirements'].includes(r.module)&&others.some(x=>x.title.trim().toLowerCase()===r.title.trim().toLowerCase()))return 'A record with this name already exists in this project.';
 if(r.module==='phases'&&others.reduce((sum,x)=>sum+Number(x.data?.weight||0),Number(d.weight||0))>100.00001)return 'Total phase weights cannot exceed 100%.';
 if(r.module==='sprints'&&r.status!=='Cancelled'&&others.some(x=>x.data?.start&&x.data?.due&&d.start<=x.data.due&&d.due>=x.data.start))return 'Sprint dates overlap an existing iteration in this project.';
 return '';
}

export function projectProgress(p,records){const m=projectMetrics(p,records),weighted=weightedProgress(m.phases);return {value:weighted??(m.tasks.length?Math.round(m.completed/m.tasks.length*100):null),basis:weighted!==null?'Weighted phase progress':'Task completion'};}

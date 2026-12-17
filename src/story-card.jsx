import React from 'react';
import {recordType} from './delivery-access.js';
import {assignmentDate,tasksUnder,workLabel} from './hierarchy-model.js';
import {itemKey,terminal} from './boards-model.js';
export function StoryCard({r,records,projects,person,open}){
 const tasks=tasksUnder(r,records),done=tasks.filter(t=>t.status==='Done').length,kind=recordType(r);
 return <button type="button" className="story-card-inner" onClick={()=>open(r)} aria-label={'Open '+r.title}>
 <div className="story-card-meta"><span>{projects.find(p=>p.id===r.project_id)?.title||'Project'}</span><span className="story-key">{itemKey(r,projects)}</span></div>
 <div className="story-card-title"><span className={'type-mark type-'+kind.toLowerCase()}>{kind==='Bug'?'!':'▤'}</span><strong>{r.title}</strong></div><div className="story-card-meta"><span>{workLabel(kind)} · {r.status}</span><span>{r.data?.priority||'—'}</span></div>
 <div className="story-card-details"><span className="person"><span className="mini-avatar">{person(r.owner_id).slice(0,2).toUpperCase()}</span>{person(r.owner_id)}</span><span>Assigned: {assignmentDate(r)}</span>{r.data?.due&&<span>ETA: {r.data.due}</span>}</div>
 <div className="story-card-tasks"><div><b>{done}/{tasks.length} tasks</b><span>View details ›</span></div>{tasks.length>0&&<div className="bar"><span style={{width:done/tasks.length*100+'%'}}/></div>}<div className="story-task-ids">{tasks.slice(0,3).map(t=><span key={t.id}>{itemKey(t,projects)}</span>)}{tasks.length>3&&<span>+{tasks.length-3}</span>}</div></div>
 </button>
}

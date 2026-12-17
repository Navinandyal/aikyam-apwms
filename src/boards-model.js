import {recordType} from './delivery-access.js';
export const terminal = new Set(['Done','Closed','Cancelled','Rejected','Duplicate','Completed']);
export const emptyFilters = Object.freeze({text:'',status:'',type:'',priority:'',owner:'',project:'',sprint:'',area:'',mine:false});
export function itemKey(r,projects){return `${projects.find(p=>p.id===r.project_id)?.data?.key||'WORK'}-${r.display_number??r.id.slice(0,6).toUpperCase()}`;}
export function filterItems(items,f,uid,projects){return items.filter(r=>{const d=r.data||{};return (!f.project||r.project_id===f.project)&&(!f.sprint||(f.sprint==='unplanned'?!r.sprint_id:r.sprint_id===f.sprint))&&(!f.status||r.status===f.status)&&(!f.type||recordType(r)===f.type)&&(!f.priority||d.priority===f.priority)&&(!f.owner||r.owner_id===f.owner)&&(!f.mine||r.owner_id===uid)&&(!f.area||String(d.area||'').toLowerCase().includes(f.area.toLowerCase()))&&(!f.text||[r.title,itemKey(r,projects),d.description,d.tags,d.area].join(' ').toLowerCase().includes(f.text.toLowerCase()));});}
export function hierarchy(items){const ids=new Set(items.map(r=>r.id)), children=new Map(), out=[],visited=new Set();for(const r of items){const p=ids.has(r.parent_id)&&r.parent_id!==r.id?r.parent_id:null;const a=children.get(p)||[];a.push(r);children.set(p,a)}function visit(r,depth){if(visited.has(r.id))return;visited.add(r.id);out.push({r,depth});for(const c of children.get(r.id)||[])visit(c,depth+1)}for(const r of children.get(null)||[])visit(r,0);for(const r of items)visit(r,0);return out;}
export function sprintSummary(items,sprint){const included=items.filter(r=>r.sprint_id===sprint.id&&r.status!=='Cancelled');const leaf=included.filter(r=>!included.some(c=>c.parent_id===r.id));const remaining=leaf.reduce((n,r)=>n+(terminal.has(r.status)?0:Number(r.data.remaining??r.data.estimate??0)),0);const capacity=Number(sprint.data.capacity||0);return {total:included.length,completed:included.filter(r=>r.status==='Done'||r.module==='bugs'&&r.status==='Closed').length,remaining,capacity,load:capacity>0?Math.round(remaining/capacity*100):null,points:included.filter(r=>r.status==='Done').reduce((n,r)=>n+Number(r.data.points||0),0)};}

// Preserve visible ancestors of matching descendants without reintroducing inaccessible or cross-project records.
const priorityOrder={Critical:0,High:1,Medium:2,Low:3};
export function backlogWithContext(matches,available){
 const index=new Map(available.map(r=>[r.id,r])),included=new Map(matches.map(r=>[r.id,r]));
 for(const r of matches){let p=index.get(r.parent_id),seen=new Set([r.id]);while(p&&p.project_id===r.project_id&&!seen.has(p.id)){included.set(p.id,p);seen.add(p.id);p=index.get(p.parent_id)}}
 return [...included.values()].sort((a,b)=>(priorityOrder[a.data?.priority]??4)-(priorityOrder[b.data?.priority]??4)||(a.display_number??0)-(b.display_number??0)||String(a.title).localeCompare(String(b.title)));
}
export function visibleTree(items,collapsed=[]){
 const rows=hierarchy(items),closed=new Set(collapsed),hiddenDepth=[];const ids=new Set(items.map(r=>r.id));const children=new Set(items.filter(r=>r.parent_id&&ids.has(r.parent_id)).map(r=>r.parent_id));
 return rows.filter(({r,depth})=>{while(hiddenDepth.length&&depth<=hiddenDepth.at(-1))hiddenDepth.pop();if(hiddenDepth.length)return false;if(closed.has(r.id))hiddenDepth.push(depth);return true}).map(x=>({...x,hasChildren:children.has(x.r.id)}));
}
export function sprintWorkload(items,sprint){
 const scoped=items.filter(r=>r.sprint_id===sprint.id&&r.status!=='Cancelled'),parents=new Set(scoped.map(r=>r.parent_id).filter(Boolean)),totals=new Map();
 for(const r of scoped.filter(r=>!parents.has(r.id))){const key=r.owner_id||'',line=totals.get(key)||{owner_id:key,items:0,remaining:0,completed:0};line.items++;if(terminal.has(r.status))line.completed++;else line.remaining+=Number(r.data.remaining??r.data.estimate??0);totals.set(key,line)}
 return [...totals.values()].sort((a,b)=>b.remaining-a.remaining);
}

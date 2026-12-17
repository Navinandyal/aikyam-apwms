// Mirror the database delivery policies. UI checks are convenience; RLS/RPCs are authoritative.
export const organizationWide = m => !!m?.active && ['Owner','Admin','HR','Auditor'].includes(m.role);
export const deliveryManager = m => !!m?.active && (['Owner','Admin','PM','Lead'].includes(m.role) || (m.role==='QA' && (m.role_code==='QAL' || m.qa_lead===true)));
export const canAccessProject = (m,p,assignments=[]) => !!p && !!m?.active && (organizationWide(m) || assignments.some(a=>a.project_id===p && a.user_id===m.user_id && (!m.org_id || a.org_id===undefined || a.org_id===m.org_id)));
export const teamManager = (m,p,assignments) => !!m?.active && ['Owner','Admin','PM'].includes(m.role) && canAccessProject(m,p,assignments);
export const canCreateProject = deliveryManager;
export const canEditWork = (m,r,assignments) => !!r && canAccessProject(m,r.project_id,assignments) && !['Client','Auditor','HR'].includes(m.role) && (deliveryManager(m) || r.owner_id===m.user_id);
export const internalMember = m => !!m?.active && !['Client','Auditor'].includes(m.role);
export const projectWorkTypes = ['Initiative','Epic','Feature','Story','Task','Daily Task','Subtask','Requirement','Change Request','Technical Debt','Research','Improvement','Risk','Issue','Milestone'];
const hierarchyParents = {Initiative:[],Epic:['Initiative'],Feature:['Epic'],Story:['Feature','Epic'],Bug:['Story','Feature','Epic'],Task:['Story','Feature','Epic','Bug'], 'Daily Task':['Story','Feature','Epic','Task','Bug'],Subtask:['Task','Daily Task','Story','Bug']};
export const canParent = (type,parentType) => !Object.hasOwn(hierarchyParents,type) || hierarchyParents[type].includes(parentType);
export function nextChildType(type){
 return ({Initiative:'Epic',Epic:'Feature',Feature:'Story',Story:'Task',Bug:'Task',Task:'Subtask','Daily Task':'Subtask'})[type] || 'Task';
}
export function assignmentBlock(project,memberId,records=[]){
 if(project.owner_id===memberId)return 'Transfer project ownership before removing its manager.';
 if(records.some(r=>r.project_id===project.id&&r.owner_id===memberId&&!['daily','time'].includes(r.module)&&!['Done','Closed','Completed','Cancelled','Rejected','Approved','Passed','Deployed','Duplicate','Skipped'].includes(r.status)))return 'Reassign unfinished work before removing this employee.';
 return '';
}

export const recordType = r => r?.module==='bugs'?'Bug':r?.data?.type||'Task';
export function childTypes(parent,allowBug=false){const type=recordType(parent);return ['Epic','Feature','Story','Task','Daily Task','Subtask',...(allowBug?['Bug']:[])].filter(t=>canParent(t,type));}

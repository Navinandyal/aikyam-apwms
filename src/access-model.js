import {deliveryManager} from './delivery-access.js';
import {byId,permission,peopleRoutes,peopleAccess} from './config.js';
const roleCodes={Owner:'OW',Admin:'AD',HR:'HR',PM:'PM',Lead:'TL',Dev:'DEV',QA:'QAE',Employee:'EMP',Client:'GST',Auditor:'AUD'};
export function screenAllowed(member,id){
 if(!member?.active||!id)return false;
 const r=member.role,c=member.role_code|| (member.qa_lead?'QAL':roleCodes[r]);
 if(!Object.hasOwn(roleCodes,r)||c==='PO'||!byId[id]&&!['dashboard','account'].includes(id))return false;
 if(['dashboard','account','notifications'].includes(id))return true;
 if(['ai','performance','portfolio'].includes(id))return false;
 if(['attendance','leave'].includes(id))return r!=='Client';
 if(peopleRoutes[id])return peopleAccess(r,id);
 if(id==='settings')return ['Owner','Admin','Auditor'].includes(r);
 if(id==='organization')return ['Owner','Admin','HR','Auditor'].includes(r);
 if(id==='employees')return r!=='Client';
 if(r==='Employee'&&['bugs','release'].includes(id))return true;
 return permission(r,byId[id]?.area)!=='-';
}
export function roleTabs(role,screen,items){
 if(screen==='organization'&&role==='Auditor')return items.filter(([k])=>['identity','structure','hierarchy','policies'].includes(k));
 if(screen==='organization'&&role==='HR')return items.filter(([k])=>['identity','structure','hierarchy','allocation','policies'].includes(k));
 if(screen==='employees'&&!['Owner','Admin','HR','Auditor','PM','Lead'].includes(role))return items.filter(([k])=>['profile','skills','projects'].includes(k));
 return items;
}

export const canManageSprint=member=>!!member?.active&&(deliveryManager(member)||member.role_code==='SM');
export function permittedBugStatuses(member,statuses){if(!member?.active||['Auditor','Client'].includes(member.role))return [];return statuses.filter(s=>!['Retested','Closed','Reopened','Rejected','Duplicate'].includes(s)||(['Owner','Admin','PM','QA','Lead'].includes(member.role)&&!(member.role==='QA'&&!(member.qa_lead||member.role_code==='QAL')&&['Closed','Rejected','Duplicate'].includes(s))));}

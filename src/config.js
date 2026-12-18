import {projectWorkTypes} from './delivery-access.js';
export const roles=['Owner','Admin','HR','PM','Lead','Dev','QA','Employee','Client','Auditor'];
export const matrix={organization:'M M V - - - - - - V',employees:'M M M V E O O O - V',projects:'M M V M E V V V S V',tasks:'M M - M E E E E S V',sprints:'M M - M E E V E S V',daily:'V V C C A O O O - C',time:'V V C C A O O O - C',leave:'C C M O C O O O - C',development:'M M - M E E V - - V',testing:'M M - M E E EA - S V',release:'A A - MA C E C - S V',documents:'M M C M E E E E S C',performance:'C C M C C O O O - -',reports:'M M C V V O V O S V',audit:'V V C C - - - - - V',settings:'M M C C - - - - - V'};
export const permission=(role,area)=>matrix[area]?.split(' ')[roles.indexOf(role)]||'-';
const f=(key,label,type='text',options=[],required=false)=>({key,label,type,options,required});
const opts=(key,label,options)=>f(key,label,'select',options);
const date=(key,label)=>f(key,label,'date'); const num=(key,label)=>f(key,label,'number');const long=(key,label)=>f(key,label,'textarea');
export const disciplines=['Frontend','Backend','API','Database','Integration','DevOps','Mobile','Other'];
const testTypes=['Functional','Integration','Regression','Performance','Security','UAT','Smoke','API','Usability','Accessibility','Negative'];
const environments=['Development','QA','Testing','Staging','Production','UAT','Demo'];
const standard=['New','To Do','In Progress','In Review','Blocked','Done','Cancelled'];
const approval=['Draft','Submitted','Clarification Requested','Rejected','Approved'];
const mod=(id,label,area,project,fields,statuses=standard)=>({id,label,area,project,fields,statuses});
export const modules=[
mod('organization','Organization settings','organization',false,[]),
mod('employees','Employee Management','employees',false,[]),
mod('portfolio','Portfolio','projects',false,[]),
mod('projects','Projects','projects',false,[f('key','Project key','text',[],true),opts('methodology','Methodology',['Agile','Waterfall','Hybrid']),date('start','Start date'),date('due','Target end date'),long('scope','Scope / objectives'),opts('category','Project category',['Internal projects','Client projects','SaaS product development','Mobile application development','Web application development','AI/ML development','Research and development','Maintenance projects','Support and enhancement projects']),opts('engagement','Project type',['Internal initiative','Fixed scope','Time and materials','Retainer / support','Product development']),opts('priority','Priority',['Medium','Low','High','Critical']),f('client','Client organization'),long('risks','Risks / dependencies')],['Planning','Active','On Hold','Completed','Cancelled']),
mod('phases','Phases & milestones','projects',true,[num('weight','Phase weight (%)'),num('progress','Completion (%)'),date('start','Planned start'),date('due','Planned end'),long('gate','Gate criteria')],['Not Started','In Progress','Submitted','Approved','Rejected']),
mod('requirements','Requirements','tasks',true,[opts('type','Requirement type',['Functional','Non-functional']),opts('priority','Priority',['Must','Should','Could']),long('criteria','Acceptance criteria'),long('description','Description')],approval),
mod('tasks','Boards & Work Items','tasks',true,[opts('type','Work item type',projectWorkTypes),opts('priority','Priority',['Low','Medium','High','Critical']),date('due','Due date'),num('estimate','Estimated minutes'),num('progress','Completion (%)'),long('description','Description / acceptance criteria'),f('area','Area path'),num('points','Story points'),num('remaining','Remaining work (minutes)'),f('tags','Tags (comma separated)'),opts('discipline','Development discipline',disciplines)]),
mod('sprints','Sprint Planning','sprints',true,[date('start','Start date'),date('due','ETA / end date'),num('capacity','Legacy capacity (minutes)'),long('goal','Sprint goal')],['Planning','Active','Completed','Cancelled']),
mod('daily','Daily updates','daily',true,[date('date','Work date'),num('minutes','Actual minutes'),num('estimate','Estimated minutes'),num('progress','Completion (%)'),long('description','Work completed'),long('blocker','Blockers'),long('plan','Tomorrow’s plan')],approval),
mod('time','Timesheets','time',false,[opts('type','Record type',['Timesheet','Attendance']),date('date','Work date'),num('minutes','Logged minutes'),f('checkin','Check-in','time'),f('checkout','Check-out','time'),opts('attendance','Attendance',['Present','Absent','On Leave','Half Day']),long('description','Notes')],approval),
mod('attendance','Attendance','time',false,[]),
mod('leave','Leave Management','leave',false,[opts('type','Leave type',['Casual','Sick','Earned','Unpaid','Compensatory']),date('start','From'),date('due','To'),opts('half','Day type',['Full day','First half','Second half']),long('reason','Private reason')],approval),
mod('development','Development Management','development',true,[opts('discipline','Discipline',disciplines),f('work_id','Work item'),opts('provider','Repository provider',['GitHub','GitLab','Bitbucket','Azure Repos','Other']),opts('link_type','Reference type',['Branch','Commit','Pull request']),f('branch','Repository / branch'),f('url','Code reference URL','url'),opts('pr_state','Pull request state',['Open','Merged','Closed']),long('description','Development notes')]),
mod('reviews','Code Review Management','development',true,[f('work_id','Work item'),f('reviewer_id','Assigned reviewer'),f('url','Pull request URL','url'),f('repository','Repository'),long('description','Review notes')],['Draft','Submitted','In Review','Changes Requested','Approved','Rejected','Dismissed']),
mod('testing','Testing & QA Management','testing',true,[f('plan','Test plan'),opts('type','Test type',['Functional','Regression','API','Negative','Performance','Security']),opts('environment','Environment',['Development','QA','Staging','Production']),long('preconditions','Preconditions'),long('steps','Test steps'),long('expected','Expected result'),long('actual','Actual result')],['Not Executed','In Progress','Passed','Failed','Blocked','Skipped']),
mod('bugs','Bug & Defect Management','testing',true,[opts('severity','Severity',['Trivial','Minor','Major','Critical','Blocker']),opts('priority','Priority',['Low','Medium','High','Critical']),opts('environment','Environment',environments),f('area','Area path'),long('repro','Reproduction steps'),long('expected','Expected result'),long('actual','Actual result'),long('system','System information'),f('build','Found in build'),f('integratedBuild','Fixed in build'),f('evidence','Evidence URL','url'),long('resolution','Resolution / retest evidence'),f('test_result_id','Failed test result'),f('duplicate_id','Duplicate of bug'),f('related_work_id','Related work item')],['New','Assigned','In Progress','Fixed','Ready for Retest','Retested','Closed','Reopened','Rejected','Duplicate','Deferred']),
mod('release','Release & Deployment Management','release',true,[opts('environment','Environment',environments),date('due','Planned date'),f('run_id','Required test run'),long('gate','Release notes / included work'),long('rollback','Rollback plan'),long('verification','Deployment verification')],['Draft','Submitted','Approved','Rejected','Deployed','Failed','Rolled Back']),
mod('testplans','Test plan','testing',true,[f('component','Component / module'),long('objectives','Objectives'),long('scope','Test scope'),opts('environment','Test environment',environments),date('start','Start date'),date('due','End date'),long('entry','Entry criteria'),long('exit','Exit criteria')],['Draft','Active','Completed','Archived']),
mod('testcases','Test case','testing',true,[f('plan_id','Test plan'),f('work_id','Requirement / story'),opts('type','Test type',testTypes),opts('priority','Priority',['Low','Medium','High','Critical']),long('preconditions','Preconditions'),long('steps','Ordered test steps (one per line)'),long('expected','Expected result'),f('automation_ref','Automation reference')],['Draft','Ready','Obsolete']),
mod('testruns','Test run','testing',true,[f('plan_id','Test plan'),opts('environment','Environment',environments),f('build','Build / version'),long('notes','Run notes')],['Planned','In Progress','Completed','Aborted']),
mod('testresults','Test result','testing',true,[f('run_id','Test run'),f('case_id','Test case'),num('case_version','Case version'),long('snapshot','Case snapshot'),long('actual','Actual result / reason'),f('evidence','Evidence URL','url'),f('bug_id','Linked defect'),long('no_defect','Reason no defect is required')],['Not Executed','Passed','Failed','Blocked','Retest Required','Not Applicable']),
mod('releaseqa','Release QA sign-off','testing',true,[f('release_id','Release'),long('notes','QA sign-off evidence')],['Draft','Approved','Rejected']),
mod('documents','Documents','documents',true,[opts('category','Category',['Requirements','Design','Architecture','QA','Release','Other']),f('version','Version'),f('url','Private external document link','url'),long('description','Description')],approval),
mod('collaboration','Discussions','documents',true,[opts('type','Type',['Discussion','Announcement']),long('message','Message')],['Open','Closed']),
mod('performance','Performance reviews','performance',false,[f('cycle','Review cycle'),long('goal','Goals'),long('assessment','Self-assessment'),long('feedback','Human reviewer feedback'),num('rating','Human rating (1–5)')],approval),
mod('reports','Reports & Analytics','reports',false,[]),
mod('ai','AI Assistant','reports',false,[]),
mod('notifications','Notifications','notifications',false,[]),
mod('settings','Access & settings','settings',false,[]),
mod('audit','Audit Logs','audit',false,[])
];
// Dedicated navigation entries reuse existing guarded organization components.
export const peopleRoutes={
  departments:{label:'Departments',area:'organization',screen:'organization',tab:'structure',kind:'department'},
  teams:{label:'Teams & allocation',area:'organization',screen:'organization',tab:'structure',kind:'team'},
  designations:{label:'Designations',area:'organization',screen:'organization',tab:'structure',kind:'designation'},
  hierarchy:{label:'Reporting hierarchy',area:'organization',screen:'organization',tab:'hierarchy'},
  locations:{label:'Locations',area:'organization',screen:'organization',tab:'structure',kind:'location'},
  calendars:{label:'Work & holiday calendars',area:'organization',screen:'organization',tab:'structure',kind:'work_calendar'},
  catalogues:{label:'Organization catalogues',area:'organization',screen:'organization',tab:'structure',kind:'leave_type'},
  policies:{label:'Organization policies',area:'organization',screen:'organization',tab:'policies'},
  invitations:{label:'Employee invitations',area:'employees',screen:'employees',tab:'invites'},
  myprofile:{label:'My employee profile',area:'employees',screen:'employees',tab:'profile'},
  myskills:{label:'Skills & certifications',area:'employees',screen:'employees',tab:'skills'},
  accessroles:{label:'Roles & permissions',area:'settings',screen:'settings',tab:'roles'}
};
export function peopleAccess(role,id){if(!peopleRoutes[id])return false;if(['invitations'].includes(id))return ['Owner','Admin','HR'].includes(role);if(['myprofile','myskills'].includes(id))return !!role&&!['Client','Auditor'].includes(role);if(id==='accessroles')return ['Owner','Admin','Auditor'].includes(role);return ['Owner','Admin','HR','Auditor'].includes(role);}
export const groups=[['Overview',['dashboard']],['Organization & Employees',['organization','employees']],['Attendance & Leave',['attendance']],['Projects & planning',['projects','requirements']],['Execution',['tasks','sprints','daily']],['Engineering & quality',['development','reviews','testing','bugs','release']],['Collaboration & admin',['documents','collaboration','reports','ai','notifications','settings','audit']]];
export const byId={...Object.fromEntries(modules.map(m=>[m.id,m])),...peopleRoutes};
export const approvalModules=['phases','requirements','daily','time','leave','reviews','release','documents','performance'];
export const bugTransitions={New:['Assigned','Rejected','Duplicate','Deferred'],Assigned:['In Progress','Deferred'], 'In Progress':['Fixed','Deferred'],Fixed:['Ready for Retest'],'Ready for Retest':['Retested','Reopened'],Retested:['Closed','Reopened'],Closed:['Reopened'],Reopened:['Assigned','In Progress'],Rejected:[],Duplicate:[],Deferred:['Assigned']};
export function weightedProgress(phases){const valid=phases.filter(p=>Number(p.data?.weight)>0&&p.status!=='Cancelled');let weight=valid.reduce((s,p)=>s+Number(p.data.weight),0);return weight?Math.round(10*valid.reduce((s,p)=>s+Number(p.data.weight)*Math.min(p.status==='Approved'?100:99,Math.max(0,Number(p.data.progress)||0)),0)/weight)/10:null;}
export function csv(rows){return rows.map(row=>row.map(v=>{let s=String(v??'');if(/^[\s]*[=+@-]/.test(s))s="'"+s;return '"'+s.replaceAll('"','""')+'"'}).join(',')).join('\r\n');}

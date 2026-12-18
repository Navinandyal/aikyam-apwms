export const localDay=(zone='Asia/Kolkata',date=new Date())=>{const parts=Object.fromEntries(new Intl.DateTimeFormat('en-CA',{timeZone:zone,year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(date).map(p=>[p.type,p.value]));return `${parts.year}-${parts.month}-${parts.day}`};
export const isDay=d=>typeof d==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(d)&&Number.isFinite(Date.parse(d))&&new Date(d).toISOString().slice(0,10)===d;
export function monthDays(day){const [y,m]=day.split('-').map(Number),first=new Date(Date.UTC(y,m-1,1)),count=new Date(Date.UTC(y,m,0)).getUTCDate();return {offset:(first.getUTCDay()+6)%7,days:Array.from({length:count},(_,i)=>`${y}-${String(m).padStart(2,'0')}-${String(i+1).padStart(2,'0')}`)}}
export function shiftMonth(day,amount){const [y,m]=day.split('-').map(Number);return new Date(Date.UTC(y,m-1+amount,1)).toISOString().slice(0,10)}
export function attendanceMetrics(rows){return {total:rows.length,present:rows.filter(r=>['Present','Half Day'].includes(r.status)).length,absent:rows.filter(r=>r.status==='Absent').length,leave:rows.filter(r=>['On Leave','Half Day Leave'].includes(r.status)).length,missing:rows.filter(r=>r.status==='Not recorded').length,off:rows.filter(r=>['Holiday','Weekly Off'].includes(r.status)).length,minutes:rows.reduce((s,r)=>s+(Number(r.minutes)||0),0)}}
export const duration=m=>m==null?'—':`${Math.floor(m/60)}h ${String(m%60).padStart(2,'0')}m`;
export const clockTime=(v,zone)=>v?new Intl.DateTimeFormat('en-IN',{timeZone:zone,hour:'2-digit',minute:'2-digit',hour12:true}).format(new Date(v)):'—';
export const modes=['Office','Remote','Client site','Travel'];
export const leaveTypes=['Casual','Sick','Earned','Unpaid','Compensatory','Other'];
export function leaveIssue(x,existing=[]){if(!leaveTypes.includes(x.t)||!isDay(x.f)||!isDay(x.l)||x.l<x.f)return 'Choose a valid leave type and date range.';if((Date.parse(x.l)-Date.parse(x.f))/86400000>365)return 'Leave cannot span more than 366 calendar days.';if(!['Full day','First half','Second half'].includes(x.h)||x.h!=='Full day'&&x.f!==x.l)return 'Half-day leave must be for a single date.';if(!x.why?.trim()||x.why.length>2000)return 'Enter a reason (up to 2,000 characters).';if(existing.some(r=>['Pending','Approved'].includes(r.status)&&r.start_date<=x.l&&r.end_date>=x.f))return 'This request overlaps existing leave.';return ''}
export function leaveMetrics(rows,day,taken={}){return {onLeave:new Set(rows.filter(r=>r.status==='Approved'&&(Array.isArray(r.covered_days)?r.covered_days.includes(day):r.start_date<=day&&r.end_date>=day)).map(r=>r.user_id)).size,pending:rows.filter(r=>r.status==='Pending').length,approved:rows.filter(r=>r.status==='Approved').length,taken:Object.values(taken).reduce((s,n)=>s+Number(n),0)}}
export function locationOnce(nav=globalThis.navigator){return new Promise((resolve,reject)=>{if(!nav?.geolocation)return reject(Error('Location is unavailable in this browser. Continue without location.'));nav.geolocation.getCurrentPosition(p=>resolve({lat:Number(p.coords.latitude.toFixed(3)),lon:Number(p.coords.longitude.toFixed(3)),accuracy:Math.ceil(p.coords.accuracy)}),()=>reject(Error('Location permission denied or unavailable. You can continue without location.')),{enableHighAccuracy:false,timeout:8000,maximumAge:0})})}
// Elapsed time is derived from the persisted UTC timestamp, not accumulated ticks.
export function attendanceSeconds(start,end,now=Date.now()){
 const a=Date.parse(start),b=end?Date.parse(end):now;
 return Number.isFinite(a)&&Number.isFinite(b)?Math.max(0,Math.floor((b-a)/1000)):null;
}
export function elapsedClock(seconds){
 if(seconds==null)return '—';
 return [Math.floor(seconds/3600),Math.floor(seconds/60)%60,seconds%60].map(v=>String(v).padStart(2,'0')).join(':');
}
export function attendanceNeedsReview(start,end,now=Date.now()){return (attendanceSeconds(start,end,now)??0)>86400;}

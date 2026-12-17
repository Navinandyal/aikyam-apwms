export const catalogueGroups=[['Structure',['department','team','designation','location']],['Calendars',['work_calendar','holiday_calendar']],['Skills',['skill']]];
export const visibleKinds=catalogueGroups.flatMap(x=>x[1]);
export const weekdayNames=['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
export function toggleDay(days,day){const selected=new Set(String(days||'').split(',').filter(Boolean).map(Number));if(selected.has(day))selected.delete(day);else selected.add(day);return [...selected].sort((a,b)=>a-b).join(',');}
export function addHoliday(dates,date){if(!date)return dates||'';return [...new Set([...String(dates||'').split(',').filter(Boolean),date])].sort().join(',');}
export function removeHoliday(dates,date){return String(dates||'').split(',').filter(x=>x&&x!==date).join(',');}
export function defaultCalendar(policies,timezone){const working=policies.find(x=>x.key==='working')?.value;return {days:working?.days||'1,2,3,4,5',minutes:working?.minutes??480,timezone};}
export function calendarSummary(details={}){const days=String(details.days||'').split(',').filter(Boolean);return `${days.map(x=>weekdayNames[Number(x)-1]||x).join(', ')} · ${(Number(details.minutes||0)/60).toFixed(2).replace(/\.?0+$/,'')} h/day`;}

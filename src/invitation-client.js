export async function sendInvitation(sb,args,transport='server',fetcher=fetch){
 try{const {data,error}=await sb.auth.getSession();if(error||!data.session)throw Error('Sign in before inviting an employee.');
  const r=await fetcher('/api/employee-invite',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+data.session.access_token},body:JSON.stringify(args),signal:AbortSignal.timeout(45000)});
  const body=await r.json().catch(()=>null);if(!r.ok||!body||body.status!=='sent')return {error:new Error(body?.error||'Invitation server is unavailable. Run the APWMS Node/Vite server, and verify server email-provider configuration. Check history before resending.')};return {data:body};
 }catch(e){return {error:new Error(e.message+' Check invitation history before resending.')}}
}

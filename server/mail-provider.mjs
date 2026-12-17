import {smtpConfig,sendGoogleMail,smtpFailure} from './google-smtp.mjs';
const address=/^[^\s@<>\r\n]+@[^\s@<>\r\n]+\.[^\s@<>\r\n]+$/;
const providerName=env=>String(env.APWMS_MAIL_PROVIDER||'google-smtp').trim().toLowerCase();
export function invitationConfig(env) {
 const config={...env,SUPABASE_URL:env.VITE_SUPABASE_URL||env.SUPABASE_URL,SUPABASE_ANON_KEY:env.VITE_SUPABASE_ANON_KEY||env.SUPABASE_ANON_KEY,APWMS_APP_URL:String(env.APWMS_APP_URL||env.RENDER_EXTERNAL_URL||'').trim()};
 return config;
}
export function resendConfig(env){
 const apiKey=String(env.RESEND_API_KEY||'').trim(),from=String(env.APWMS_INVITE_FROM||'').trim();
 if(!apiKey||!address.test(from))throw Error('Set RESEND_API_KEY and APWMS_INVITE_FROM (a sender at your verified domain) in server environment variables.');
 return {apiKey,from};
}
export function missingInviteConfig(env){
 const fields=['APWMS_APP_URL','SUPABASE_SERVICE_ROLE_KEY','SUPABASE_URL','SUPABASE_ANON_KEY'].filter(k=>!String(env[k]||'').trim());
 if(fields.length)return 'Invitation server needs '+fields.join(', ')+' in server environment variables.';
 try{
  const u=new URL(env.APWMS_APP_URL);
  if(!['https:','http:'].includes(u.protocol)||u.protocol==='http:'&&!['localhost','127.0.0.1'].includes(u.hostname)||u.username||u.password||u.pathname!=='/'||u.search||u.hash)throw Error();
 }catch{return 'Set APWMS_APP_URL to the public application origin, including https:// and no path.';}
 try{
  const provider=providerName(env);
  if(provider==='google-smtp')smtpConfig(env);
  else if(provider==='resend')resendConfig(env);
  else throw Error('APWMS_MAIL_PROVIDER must be google-smtp or resend.');
  return '';
 }catch(e){return e.message}
}
export async function sendResendMail(env,message,fetcher=fetch){
 const {apiKey,from}=resendConfig(env);
 let r;
 try{r=await fetcher('https://api.resend.com/emails',{
  method:'POST',headers:{Authorization:'Bearer '+apiKey,'Content-Type':'application/json',...(message.invitationId?{'Idempotency-Key':'apwms-invite/'+message.invitationId}:{})},
  body:JSON.stringify({from:'AIKYAM · People & Operations <'+from+'>',to:[message.to],subject:message.subject,html:message.html,text:message.text}),signal:AbortSignal.timeout(15000)
 })}catch{throw Object.assign(Error('Email API request could not be confirmed'),{code:'RESEND_NETWORK'})}
 if(!r.ok)throw Object.assign(Error('Email API did not accept the request'),{code:'RESEND_REJECTED',status:r.status});
 const body=await r.json().catch(()=>null);
 if(typeof body?.id!=='string'||!body.id)throw Object.assign(Error('Email API response could not be confirmed'),{code:'RESEND_NETWORK'});
 return {messageId:body.id};
}
export function sendInviteMail(env,message,dependencies={}){
 const p=providerName(env);
 if(p==='resend')return sendResendMail(env,message,dependencies.fetcher);
 if(p==='google-smtp'){const {invitationId,...payload}=message;return sendGoogleMail(env,payload,dependencies.createTransport)}
 throw Error('Invalid mail provider');
}
export function inviteMailFailure(env,e){
 if(providerName(env)!=='resend')return smtpFailure(e);
 if(e?.status===401||e?.status===403)return 'Email API authorization failed. Check the Resend API key and verified sending domain.';
 if(e?.status===429)return 'Email API rate limit reached. Check invitation history before retrying.';
 if(e?.code==='RESEND_REJECTED')return 'Email API rejected the invitation. Verify the recipient, sending domain and account configuration.';
 return 'Email API did not confirm delivery. Check invitation history and provider logs before resending.';
}

import {gmailApiConfig,sendGmailApi} from './gmail-api.mjs';
import {smtpConfig,sendGoogleMail,smtpFailure} from './google-smtp.mjs';
const address=/^[^\s@<>\r\n]+@[^\s@<>\r\n]+\.[^\s@<>\r\n]+$/;
export function providerName(env){
 const provider=String(env.APWMS_MAIL_PROVIDER||'auto').trim().toLowerCase();
 if(provider!=='auto')return provider;
 if(env.GMAIL_CLIENT_ID||env.GMAIL_REFRESH_TOKEN)return 'gmail-api';
 if(env.RESEND_API_KEY)return 'resend';
 if(env.APWMS_PRODUCTION||env.RENDER==='true'||env.RENDER_EXTERNAL_URL)return 'gmail-api';
 return 'google-smtp';
}
const loopback=u=>['localhost','127.0.0.1','[::1]'].includes(u.hostname);
function asOrigin(value,production=false){
 try{const u=new URL(String(value||'').trim());if(u.username||u.password||u.pathname!=='/'||u.search||u.hash||!(u.protocol==='https:'||!production&&u.protocol==='http:'&&loopback(u))||production&&loopback(u))return null;return u.origin}catch{return null}
}
export function invitationConfig(env) {
 const render=env.RENDER==='true'||!!env.RENDER_EXTERNAL_URL,external=asOrigin(env.RENDER_EXTERNAL_URL,true);
 const explicit=String(env.APWMS_APP_URL||'').trim();
 let staleLocal=false,staleRender=false;try{const u=new URL(explicit);staleLocal=loopback(u);staleRender=!!external&&u.hostname.endsWith('.onrender.com')&&u.origin!==external}catch{}
 // Render's platform-provided origin is trusted; stale local .env values must never become email links.
 const publicApp=render&&(staleLocal||staleRender)?(external||''):explicit||external||'';
 const configuredOrigins=String(env.APWMS_ALLOWED_ORIGINS||'').split(',').map(x=>asOrigin(x,render)).filter(Boolean);
 const allowed=[...new Set([...configuredOrigins,...(external?[external]:[])])];
 return {...env,SUPABASE_URL:env.VITE_SUPABASE_URL||env.SUPABASE_URL,SUPABASE_ANON_KEY:env.VITE_SUPABASE_ANON_KEY||env.SUPABASE_ANON_KEY,APWMS_APP_URL:publicApp,APWMS_ALLOWED_ORIGINS:allowed.join(','),APWMS_PRODUCTION:render};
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
  if(!asOrigin(u.toString(),env.APWMS_PRODUCTION))throw Error();
 }catch{return 'Set APWMS_APP_URL to the public application origin, including https:// and no path.';}
 try{
  const provider=providerName(env);
  if(provider==='google-smtp'){if(String(env.APWMS_RENDER_PLAN||'').toLowerCase()==='free')throw Error('Render Free blocks SMTP. Set APWMS_MAIL_PROVIDER=gmail-api or resend and configure its HTTPS credentials.');smtpConfig(env);}
  else if(provider==='gmail-api')gmailApiConfig(env);
  else if(provider==='resend')resendConfig(env);
  else throw Error('APWMS_MAIL_PROVIDER must be auto, google-smtp, gmail-api or resend.');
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
 if(p==='gmail-api')return sendGmailApi(env,message,dependencies.fetcher);
 if(p==='resend')return sendResendMail(env,message,dependencies.fetcher);
 if(p==='google-smtp'){const {invitationId,...payload}=message;return sendGoogleMail(env,payload,dependencies.createTransport)}
 throw Error('Invalid mail provider');
}
export function inviteMailFailure(env,e){
 const provider=providerName(env);
 if(provider==='gmail-api'){
  if(e?.stage==='token'&&e?.code==='GMAIL_REJECTED')return 'Gmail OAuth authorization failed. Check OAuth client credentials, the refresh token and gmail.send permission.';
  if(e?.status===401||e?.status===403)return 'Gmail API authorization failed. Enable Gmail API and grant gmail.send permission to the sender.';
  if(e?.status===429)return 'Gmail API quota reached. Check invitation history before resending.';
  return 'Gmail API did not confirm the invitation. Check Google account and invitation history before resending.';
 }
 if(provider==='google-smtp'){
  const message=smtpFailure(e);
  return env.APWMS_PRODUCTION&&message.includes('connection failed')?'Google SMTP cannot connect from Render. Free services block ports 465 and 587. Use APWMS_MAIL_PROVIDER=gmail-api (Google OAuth over HTTPS) or resend, or upgrade to a paid Render service. Check invitation history before resending.':message;
 }
 if(e?.status===401||e?.status===403)return 'Email API authorization failed. Check the Resend API key and verified sending domain.';
 if(e?.status===429)return 'Email API rate limit reached. Check invitation history before retrying.';
 if(e?.code==='RESEND_REJECTED')return 'Email API rejected the invitation. Verify the recipient, sending domain and account configuration.';
 return 'Email API did not confirm delivery. Check invitation history and provider logs before resending.';
}

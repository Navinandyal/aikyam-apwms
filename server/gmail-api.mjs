const address=/^[^\s@<>\r\n]+@[^\s@<>\r\n]+\.[^\s@<>\r\n]+$/;
export function gmailApiConfig(env){
 const user=String(env.GMAIL_USER||env.SMTP_USER||'').trim();
 const clientId=String(env.GMAIL_CLIENT_ID||'').trim(),clientSecret=String(env.GMAIL_CLIENT_SECRET||'').trim(),refreshToken=String(env.GMAIL_REFRESH_TOKEN||'').trim();
 if(!address.test(user)||!clientId||!clientSecret||!refreshToken)throw Error('Gmail API requires GMAIL_USER, GMAIL_CLIENT_ID, GMAIL_CLIENT_SECRET and GMAIL_REFRESH_TOKEN in server environment variables.');
 return {user,clientId,clientSecret,refreshToken};
}
async function request(fetcher,url,options,stage){
 let response;try{response=await fetcher(url,{...options,signal:AbortSignal.timeout(15000)});}catch{throw Object.assign(Error('Gmail HTTPS request not confirmed'),{code:'GMAIL_NETWORK',stage});}
 if(!response.ok)throw Object.assign(Error('Gmail API request rejected'),{code:'GMAIL_REJECTED',stage,status:response.status});
 return response.json().catch(()=>null);
}
export async function sendGmailApi(env,message,fetcher=fetch){
 const c=gmailApiConfig(env);
 if(!address.test(message.to))throw Error('Invalid recipient');
 const auth=await request(fetcher,'https://oauth2.googleapis.com/token',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({client_id:c.clientId,client_secret:c.clientSecret,refresh_token:c.refreshToken,grant_type:'refresh_token'})},'token');
 if(!auth?.access_token)throw Object.assign(Error('Gmail token unavailable'),{code:'GMAIL_REJECTED',stage:'token'});
 const {default:MailComposer}=await import('nodemailer/lib/mail-composer/index.js');
 const mime=await new MailComposer({from:{name:'AIKYAM · People & Operations',address:c.user},to:message.to,subject:message.subject,text:message.text,html:message.html,disableFileAccess:true,disableUrlAccess:true}).compile().build();
 const sent=await request(fetcher,'https://gmail.googleapis.com/gmail/v1/users/me/messages/send',{method:'POST',headers:{Authorization:'Bearer '+auth.access_token,'Content-Type':'application/json'},body:JSON.stringify({raw:mime.toString('base64url')})},'send');
 if(typeof sent?.id!=='string'||!sent.id)throw Object.assign(Error('Gmail delivery not confirmed'),{code:'GMAIL_NETWORK',stage:'send'});
 return {messageId:sent.id};
}

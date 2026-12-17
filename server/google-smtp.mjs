const email=/^[^\s@<>\r\n]+@[^\s@<>\r\n]+\.[^\s@<>\r\n]+$/;
export function smtpConfig(env){
 const user=String(env.SMTP_USER||'').trim(), pass=String(env.SMTP_PASS||'').replace(/\s/g,'');
 const port=Number(env.SMTP_PORT||465);
 if(!email.test(user)||!pass||![465,587].includes(port))throw new Error('Set SMTP_USER, SMTP_PASS (Google App Password) and SMTP_PORT (465 or 587) in the server .env.');
 return {host:'smtp.gmail.com',port,secure:port===465,requireTLS:port===587,auth:{user,pass},connectionTimeout:10000,greetingTimeout:10000,socketTimeout:20000,tls:{minVersion:'TLSv1.2',rejectUnauthorized:true}};
}
export function missingInviteConfig(env){const fields=['APWMS_APP_URL','SUPABASE_SERVICE_ROLE_KEY','SUPABASE_URL','SUPABASE_ANON_KEY'].filter(k=>!env[k]);if(fields.length)return 'Invitation server needs '+fields.join(', ')+' in the server .env. Restart after configuration.';try{smtpConfig(env);return ''}catch(e){return e.message}}
export async function sendGoogleMail(env,message,createTransport){const config=smtpConfig(env);const create=createTransport||(await import('nodemailer')).default.createTransport;const transporter=create(config);try{const result=await transporter.sendMail({...message,from:{name:'AIKYAM · People & Operations',address:config.auth.user},envelope:{from:config.auth.user,to:[message.to]},disableFileAccess:true,disableUrlAccess:true});if(!result.accepted?.length||result.rejected?.length)throw new Error('SMTP recipient not accepted');return result;}finally{transporter.close?.()}}
export function smtpFailure(e){if(e?.code==='EAUTH'||e?.responseCode===535)return 'Google SMTP authentication failed. Verify SMTP_USER and a valid Google App Password.';if(['ECONNECTION','ETIMEDOUT','ESOCKET','ECONNREFUSED','EDNS'].includes(e?.code))return 'Google SMTP connection failed. Verify outbound SMTP access and port 465 or 587.';return 'Google SMTP did not confirm delivery. Check invitation history and email configuration before resending.';}

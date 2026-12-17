// Explicit opt-in check: authenticates with Gmail, does not send any message.
import {smtpConfig,smtpFailure} from '../server/google-smtp.mjs';
let transporter;try{const config=smtpConfig(process.env);const mail=(await import('nodemailer')).default;transporter=mail.createTransport(config);await transporter.verify();console.log('Google SMTP authenticated. No email sent.');}catch(e){console.error(e.code==='ERR_MODULE_NOT_FOUND'?'Install dependencies first (npm install).':smtpFailure(e));process.exitCode=1;}finally{transporter?.close();}

import test from 'node:test';
import assert from 'node:assert/strict';
import {attendanceSeconds,elapsedClock,attendanceNeedsReview} from '../src/workforce-model.js';
import {passwordResetRedirect,recoveryToken,cleanRecoveryLink} from '../src/auth-model.js';
import {invitationConfig,missingInviteConfig} from '../server/mail-provider.mjs';
import {invitationHandler} from '../server/invitation.mjs';
import {validateOrgCall} from '../src/validation.js';
test('attendance uses original timestamps on reload, advances every second, freezes upon checkout, supports >24h',()=>{
 const start='2026-12-15T00:00:00Z',end='2026-12-16T04:05:06Z';
 const first=Date.parse(start)+123000;assert.equal(elapsedClock(attendanceSeconds(start,null,first)),'00:02:03');
 assert.equal(elapsedClock(attendanceSeconds(start,null,first+1000)),'00:02:04');
 assert.equal(elapsedClock(attendanceSeconds(start,end,Date.parse(end)+999999)),'28:05:06');
 assert.equal(attendanceNeedsReview(start,end),true);assert.equal(attendanceNeedsReview(start,null,first),false);
 assert.equal(elapsedClock(attendanceSeconds(null,null,first)),'—');
});
test('password reset uses actual HTTPS root, strips paths/query and rejects remote HTTP',()=>{
 assert.equal(passwordResetRedirect('https://apwms.onrender.com/employees?x=1#token'),'https://apwms.onrender.com/');
 assert.equal(passwordResetRedirect('http://localhost:5173'),'http://localhost:5173/');
 assert.throws(()=>passwordResetRedirect('http://example.invalid'),/HTTPS/);
 const url='https://apwms.onrender.com/?token_hash=abc&type=recovery';assert.equal(recoveryToken(url),'abc');assert.equal(cleanRecoveryLink(url),'https://apwms.onrender.com/');assert.equal(recoveryToken(url.replace('recovery','invite')),'');
});
const env={RENDER:'true',RENDER_EXTERNAL_URL:'https://apwms.onrender.com',APWMS_APP_URL:'http://localhost:5173',APWMS_ALLOWED_ORIGINS:'http://localhost:5173,https://portal.example.invalid',VITE_SUPABASE_URL:'https://db.example.invalid',VITE_SUPABASE_ANON_KEY:'sb_publishable_test',SUPABASE_SERVICE_ROLE_KEY:'test',APWMS_MAIL_PROVIDER:'resend',RESEND_API_KEY:'test',APWMS_INVITE_FROM:'hr@example.invalid'};
test('stale localhost config is ignored on Render, exact production origins preserved',async()=>{
 const config=invitationConfig(env);assert.equal(config.APWMS_APP_URL,env.RENDER_EXTERNAL_URL);assert.equal(missingInviteConfig(config),'');assert.ok(!config.APWMS_ALLOWED_ORIGINS.includes('localhost'));
 const handler=invitationHandler(config);
 for(const origin of [env.RENDER_EXTERNAL_URL,'https://portal.example.invalid'])assert.equal((await handler(new Request(env.RENDER_EXTERNAL_URL,{method:'POST',headers:{origin}}))).status,401);
 for(const origin of ['http://localhost:5173','https://other.invalid','https://apwms.onrender.com.evil.invalid','null'])assert.equal((await handler(new Request(env.RENDER_EXTERNAL_URL,{method:'POST',headers:{origin}}))).status,403);
 const custom=invitationConfig({...env,APWMS_APP_URL:'https://portal.example.invalid'});assert.equal(custom.APWMS_APP_URL,'https://portal.example.invalid');assert.ok(custom.APWMS_ALLOWED_ORIGINS.includes(env.RENDER_EXTERNAL_URL));
 assert.match(missingInviteConfig(invitationConfig({...env,RENDER_EXTERNAL_URL:''})),/APWMS_APP_URL/);
 assert.equal(invitationConfig({...env,APWMS_APP_URL:'https://old-service.onrender.com'}).APWMS_APP_URL,env.RENDER_EXTERNAL_URL);
});
test('company profile validates identity, known business fields, email and website',()=>{
 const args={o:'org',n:'Aikyam',s:'aikyam',t:'Asia/Kolkata',d:{industry:'Technology',email:'hr@example.invalid',website:'https://example.invalid'}};
 assert.doesNotThrow(()=>validateOrgCall('org_save_company_profile',args));
 assert.throws(()=>validateOrgCall('org_save_company_profile',{...args,d:{email:'bad'}}),/email/i);
 assert.throws(()=>validateOrgCall('org_save_company_profile',{...args,d:{website:'javascript:alert(1)'}}),/URL/);
 assert.throws(()=>validateOrgCall('org_save_company_profile',{...args,d:{secret:'bad'}}),/profile fields/);
});

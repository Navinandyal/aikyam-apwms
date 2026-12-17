import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile,mkdtemp,cp,writeFile,mkdir,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {createServer} from 'node:net';
import {invitationConfig,missingInviteConfig,sendInviteMail,inviteMailFailure} from '../server/mail-provider.mjs';
import {invitationHandler} from '../server/invitation.mjs';
import {validateRenderBuild} from '../server/deployment-config.mjs';
const env={RENDER:'true',RENDER_EXTERNAL_URL:'https://apwms-test.onrender.com',VITE_SUPABASE_URL:'https://db.example.invalid',VITE_SUPABASE_ANON_KEY:'sb_publishable_example',SUPABASE_SERVICE_ROLE_KEY:'test-only',APWMS_MAIL_PROVIDER:'resend',RESEND_API_KEY:'re_mock',APWMS_INVITE_FROM:'hr@example.invalid'};
test('Render external HTTPS origin default and custom origin override',()=>{
 assert.equal(invitationConfig(env).APWMS_APP_URL,env.RENDER_EXTERNAL_URL);
 assert.equal(invitationConfig({...env,APWMS_APP_URL:'https://custom.example.invalid'}).APWMS_APP_URL,'https://custom.example.invalid');
 assert.equal(missingInviteConfig(invitationConfig(env)),'');
 assert.match(missingInviteConfig(invitationConfig({...env,RESEND_API_KEY:''})),/RESEND_API_KEY/);
 assert.match(missingInviteConfig(invitationConfig({...env,APWMS_APP_URL:'http://evil.example'})),/public application origin/);
});
test('Render build refuses missing URL or privileged key',()=>{
 assert.doesNotThrow(()=>validateRenderBuild(env));
 const jwt=role=>'header.'+Buffer.from(JSON.stringify({role})).toString('base64url')+'.signature';
 assert.doesNotThrow(()=>validateRenderBuild({...env,VITE_SUPABASE_ANON_KEY:jwt('anon')}));
 assert.throws(()=>validateRenderBuild({...env,VITE_SUPABASE_ANON_KEY:jwt('service_role')}),/elevated/);
 assert.throws(()=>validateRenderBuild({...env,VITE_SUPABASE_ANON_KEY:'sb_secret_example'}),/elevated/);
 assert.throws(()=>validateRenderBuild({...env,VITE_SUPABASE_URL:''}),/VITE_SUPABASE_URL/);
});
test('Resend HTTPS with exact sender, recipient and idempotency key',async()=>{
 const r=await sendInviteMail(env,{invitationId:'id-1',to:'staff@example.invalid',subject:'Welcome',text:'text',html:'<p>text</p>'},{fetcher:async(url,opts)=>{
  assert.equal(url,'https://api.resend.com/emails');assert.equal(opts.headers.Authorization,'Bearer re_mock');assert.equal(opts.headers['Idempotency-Key'],'apwms-invite/id-1');
  assert.deepEqual(JSON.parse(opts.body),{from:'AIKYAM · People & Operations <hr@example.invalid>',to:['staff@example.invalid'],subject:'Welcome',html:'<p>text</p>',text:'text'});
  return Response.json({id:'mail-1'});
 }});
 assert.equal(r.messageId,'mail-1');
});
test('Resend rejection and network error report safe messages without automatic resend',async()=>{
 let calls=0;
 await assert.rejects(sendInviteMail(env,{to:'staff@example.invalid'},{fetcher:async()=>{calls++;return Response.json({message:'sensitive detail'},{status:403})}}),e=>{assert.equal(e.status,403);assert.match(inviteMailFailure(env,e),/authorization failed/);assert.doesNotMatch(e.message,/sensitive detail/);return true});
 assert.equal(calls,1);
 await assert.rejects(sendInviteMail(env,{to:'staff@example.invalid'},{fetcher:async()=>{throw Error('secret details')}}),e=>{assert.equal(e.code,'RESEND_NETWORK');assert.doesNotMatch(e.message,/secret details/);return true});
});
test('Google SMTP still works when explicitly selected',async()=>{
 const cfg={...env,APWMS_MAIL_PROVIDER:'google-smtp',SMTP_USER:'sender@example.invalid',SMTP_PASS:'test-app-password'};
 assert.equal(missingInviteConfig(invitationConfig(cfg)),'');
 const r=await sendInviteMail(cfg,{invitationId:'id',to:'staff@example.invalid',subject:'test'},{createTransport:()=>({sendMail:async m=>{assert.equal(m.from.address,cfg.SMTP_USER);assert.equal(m.invitationId,undefined);return {accepted:[m.to],messageId:'smtp-1'}},close(){}})});
 assert.equal(r.messageId,'smtp-1');
});
test('mock full invitation uses live Render URL and updates sent status',async()=>{
 const config=invitationConfig(env),writes=[];
 const caller={auth:{getUser:async()=>({data:{user:{id:'user'}}})},rpc:async(name)=>{assert.equal(name,'org_invite');return {data:'invite-token'}}};
 const admin={auth:{admin:{generateLink:async(opts)=>{assert.equal(opts.options.redirectTo,env.RENDER_EXTERNAL_URL+'/');return {data:{properties:{hashed_token:'token-hash'}}}}}},rpc:async(name,args)=>{writes.push([name,args]);return name==='org_invite_mail_context'?{data:{id:'invite-id',name:'Employee',company:'Aikyam',role_code:'EMP',email:'staff@example.invalid',requires_password:true}}:{data:true}}};
 const handler=invitationHandler(config,{createClient:(_url,k)=>k===env.SUPABASE_SERVICE_ROLE_KEY?admin:caller,fetcher:async(_url,opts)=>{const m=JSON.parse(opts.body);assert.match(m.text,/https:\/\/apwms-test\.onrender\.com\/\?invite=invite-token&auth_token=token-hash&auth_type=invite/);return Response.json({id:'accepted-id'})}});
 const req=new Request(env.RENDER_EXTERNAL_URL+'/api/employee-invite',{method:'POST',headers:{origin:env.RENDER_EXTERNAL_URL,authorization:'Bearer mock','content-type':'application/json'},body:JSON.stringify({o:'org',e:'staff@example.invalid',n:'Employee',c:'EMP',d:{}})});
 const res=await handler(req);assert.equal(res.status,200);assert.equal((await res.json()).status,'sent');assert.deepEqual(writes[1],['org_invite_delivery',{i:'invite-id',s:'sent',m:'accepted-id'}]);
});
test('actual Node web server serves health, SPA and protected API on Render PORT',async()=>{
 const root=await mkdtemp(join(tmpdir(),'apwms-render-test-'));
 const server=createServer();server.listen(0,'127.0.0.1');await once(server,'listening');const port=server.address().port;await new Promise(r=>server.close(r));
 let child;
 try{
  await cp(new URL('../server/',import.meta.url),join(root,'server'),{recursive:true});await mkdir(join(root,'dist'));await writeFile(join(root,'dist','index.html'),'<html>APWMS fixture</html>');
  child=spawn(process.execPath,[join(root,'server','start.mjs')],{env:{...env,PORT:String(port)},stdio:['ignore','pipe','pipe']});
  await new Promise((resolve,reject)=>{let timer=setTimeout(()=>reject(Error('Server did not start')),5000);child.stdout.on('data',d=>{if(String(d).includes('started')){clearTimeout(timer);resolve()}});child.once('exit',code=>{clearTimeout(timer);reject(Error('Server exited '+code))});child.once('error',reject)});
  const base='http://127.0.0.1:'+port;
  assert.deepEqual(await (await fetch(base+'/healthz')).json(),{status:'ok'});
  assert.equal((await fetch(base+'/')).status,200);assert.match(await (await fetch(base+'/workspace')).text(),/fixture/);
  const result=await fetch(base+'/api/employee-invite',{method:'POST',headers:{origin:env.RENDER_EXTERNAL_URL,'content-type':'application/json'},body:'{}'});assert.equal(result.status,401);
  const wrongOrigin=await fetch(base+'/api/employee-invite',{method:'POST',headers:{origin:'https://other.invalid','content-type':'application/json'},body:'{}'});assert.equal(wrongOrigin.status,403);
  assert.equal((await fetch(base+'/.env')).status,404);assert.equal((await fetch(base+'/api/unknown')).status,404);
 }finally{if(child&&!child.killed){child.kill();await once(child,'exit').catch(()=>{})}await rm(root,{recursive:true,force:true})}
});

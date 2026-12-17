import {missingInviteConfig,invitationConfig} from './mail-provider.mjs';
import {invitationHandler} from './invitation.mjs';
export function inviteMiddleware(env){
 const config=invitationConfig(env);
 const handle=invitationHandler(config);
 return async(req,res,next)=>{
  if(req.url?.split('?')[0]!=='/api/employee-invite')return next();
  const reply=(code,body)=>{res.writeHead(code,{'Content-Type':'application/json','Cache-Control':'no-store'});res.end(JSON.stringify(body));};
  if(req.method!=='POST')return reply(405,{error:'Use POST'});
  const issue=missingInviteConfig(config);if(issue)return reply(503,{error:issue});
  try{let size=0;const chunks=[];for await(const chunk of req){size+=chunk.length;if(size>16384){reply(413,{error:'Request too large'});return;}chunks.push(chunk);}const headers=new Headers();for(const k of ['authorization','origin','content-type'])if(req.headers[k])headers.set(k,String(req.headers[k]));
   const result=await handle(new Request(new URL('/api/employee-invite',config.APWMS_APP_URL),{method:'POST',headers,body:Buffer.concat(chunks)}));res.writeHead(result.status,{'Content-Type':'application/json','Cache-Control':'no-store'});res.end(await result.text());
  }catch{return reply(500,{error:'Invitation server error. Check invitation history before resending.'});}
 };
}

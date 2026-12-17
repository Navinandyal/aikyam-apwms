// Guard against deploying an unusable frontend or accidentally embedding an elevated key.
export function validateRenderBuild(env){
 if(env.RENDER!=='true')return;
 const url=String(env.VITE_SUPABASE_URL||'').trim(),key=String(env.VITE_SUPABASE_ANON_KEY||'').trim();
 try{const u=new URL(url);if(u.protocol!=='https:'||!u.hostname||u.username||u.password||url.includes('YOUR_PROJECT'))throw Error()}catch{throw Error('Set VITE_SUPABASE_URL to the HTTPS URL of your existing Supabase project in Render.')}
 let publicKey=key.startsWith('sb_publishable_')&&key.length>'sb_publishable_'.length;
 if(!publicKey){try{const payload=JSON.parse(Buffer.from(key.split('.')[1]||'','base64url').toString('utf8'));publicKey=payload.role==='anon'}catch{}}
 if(!publicKey||key===env.SUPABASE_SERVICE_ROLE_KEY)throw Error('VITE_SUPABASE_ANON_KEY must be your anon or publishable key, never your elevated service_role/secret key.');
}

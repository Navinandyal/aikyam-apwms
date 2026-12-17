import {defineConfig,loadEnv} from 'vite';
import react from '@vitejs/plugin-react';
import {inviteMiddleware} from './server/invite-middleware.mjs';
import {validateRenderBuild} from './server/deployment-config.mjs';
export default defineConfig(({mode,command})=>{const env={...loadEnv(mode,process.cwd(),''),...process.env};if(command==='build')validateRenderBuild(env);return {plugins:[react(),{name:'apwms-invitation-api',configureServer(server){server.middlewares.use(inviteMiddleware(env))},configurePreviewServer(server){server.middlewares.use(inviteMiddleware(env))}}],server:{host:'0.0.0.0',fs:{deny:['.env','.env.*','*.{crt,pem,key,p12,pfx}','**/.git/**','**/.local/**','**/demo-accounts.json','**/APWMS_Demo_Account_Credentials.*','**/supabase/.temp/**','**/server/**']}}}});

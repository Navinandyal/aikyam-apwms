// Explicit opt-in startup. Never pushes to main, includes only known source paths,
// refuses foreign remotes or pre-staged changes, and never forces a push.
import { spawnSync, spawn } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
const root=resolve(fileURLToPath(new URL('..',import.meta.url)));process.chdir(root);
const git=(args,options={})=>{const p=spawnSync('git',args,{encoding:'utf8',...options});if(p.error||p.status!==0)throw Error(`git ${args[0]} failed. ${p.stderr||p.error?.message||''}`);return (p.stdout||'').trim();};
const npm=process.platform==='win32'?'npm.cmd':'npm';
const test=()=>{const p=spawnSync(process.execPath,['--test',...['config','v2','v3','v4'].map(n=>`tests/${n}.test.mjs`)],{stdio:'inherit'});if(p.status!==0)throw Error('Local tests failed. Nothing pushed.');};
const allowed=['src','scripts','supabase','tests','.github','package.json','package-lock.json','vite.config.js','index.html','.gitignore','.env.example','.env.demo.example','.apwms-sync.example.json','README.md'];
const forbidden=/(^|\/)(\.env(?!\.example$|\.demo\.example$)[^/]*|\.local|\.apwms-sync\.json|node_modules|dist|\.temp|\.branches|demo-accounts\.json)(\/|$)|\.(pem|key|p12|pfx|db|sqlite|log)$/i;
function sync(){
 if(!existsSync('.apwms-sync.json'))throw Error('Create .apwms-sync.json from the example and explicitly enable sync. Normal npm run dev never pushes.');
 const c=JSON.parse(readFileSync('.apwms-sync.json','utf8'));
 if(c.enabled!==true||c.confirm!=='PUSH_REVIEWED_SOURCE_ONLY'||c.branch!=='apwms-dev'||!/^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\.git$/.test(c.remote))throw Error('Sync not authorized or invalid config. Use a private repository and dedicated apwms-dev branch.');
 if(!existsSync('.git'))throw Error('Initialize or clone the private repository first; the startup script will not create or overwrite repository history.');
 if(resolve(git(['rev-parse','--show-toplevel']))!==root||git(['remote','get-url','origin'])!==c.remote||git(['remote','get-url','--push','origin'])!==c.remote||git(['branch','--show-current'])!==c.branch)throw Error('Repository, branch or remote mismatch. No push.');
 const repo=c.remote.slice('https://github.com/'.length,-4);const visibility=spawnSync('gh',['repo','view',repo,'--json','visibility','--jq','.visibility'],{encoding:'utf8'});if(visibility.status!==0||visibility.stdout.trim()!=='PRIVATE')throw Error('GitHub CLI authentication and verified PRIVATE repository required. No push.');
 // Do not publish unreviewed local commit history. A new branch can start from an already-published main.
 const heads=git(['ls-remote','--heads','origin','refs/heads/'+c.branch,'refs/heads/main']).split('\n').filter(Boolean).map(line=>line.split(/\s+/));
 const remoteHead=heads.find(([,name])=>name==='refs/heads/'+c.branch)?.[0];
 const remoteMain=heads.find(([,name])=>name==='refs/heads/main')?.[0];
 const localHead=spawnSync('git',['rev-parse','--verify','HEAD'],{encoding:'utf8'});
 if(localHead.status===0&&localHead.stdout.trim()!==(remoteHead||remoteMain))throw Error('Local history differs from approved remote head. Review history and synchronize manually; no automatic push.');
 if(localHead.status!==0&&remoteHead)throw Error('Remote branch already exists. Clone it before syncing.');
 const staged=spawnSync('git',['diff','--cached','--quiet']);if(staged.status!==0)throw Error('Existing staged changes found. Review and commit or unstage them first.');
 // Fail on already tracked private files, even when the current working tree has no changes.
 const tracked=git(['ls-files','-z']).split('\0').filter(Boolean);if(tracked.some(p=>forbidden.test(p)))throw Error('Tracked confidential files detected. Remove them from tracking and inspect repository history before syncing.');
 test();
 git(['add','--',...allowed.filter(existsSync)]);
 const paths=git(['diff','--cached','--name-only','--diff-filter=ACMR','-z']).split('\0').filter(Boolean);
 try{
  for(const p of paths){if(forbidden.test(p)||!allowed.some(a=>p===a||p.startsWith(a+'/')))throw Error('Unsafe staged path: '+p);const content=git(['show',':'+p],{maxBuffer:16*1024*1024});if(/sb_secret_[A-Za-z0-9_-]{12,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|eyJ[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}|postgres(?:ql)?:\/\/[^\s'"<>]+:[^\s'"<>]+@/i.test(content))throw Error('Potential secret detected in '+p);}
 }catch(e){throw Error(e.message+'; inspect staged changes before proceeding. Nothing pushed.');}
 if(git(['diff','--cached','--name-only']))git(['commit','-m','APWMS reviewed workspace update'],{stdio:'inherit'});
 git(['push','origin','HEAD:refs/heads/'+c.branch],{stdio:'inherit'});
 console.log('Source pushed. GitHub Actions will validate and migrate the configured staging database. This is not confirmation of a successful remote migration.');
}
try{sync();const child=spawn(npm,['run','dev'],{stdio:'inherit',shell:process.platform==='win32'});child.on('exit',c=>process.exit(c??1));child.on('error',e=>{console.error(e.message);process.exit(1)});}catch(e){console.error(e.message);process.exitCode=1;}

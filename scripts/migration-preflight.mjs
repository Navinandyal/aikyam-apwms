// Refuse unexpected targets and manually installed, unregistered baselines.
import {spawnSync} from 'node:child_process';
const ref=process.env.SUPABASE_PROJECT_REF, raw=process.env.SUPABASE_DB_URL;
if(!ref||!raw||!/^[a-z0-9]{20}$/.test(ref))throw Error('Missing explicit environment project reference or database URL');
const u=new URL(raw);const direct=u.hostname===`db.${ref}.supabase.co`&&decodeURIComponent(u.username)==='postgres';const pool=u.hostname.endsWith('.pooler.supabase.com')&&decodeURIComponent(u.username)===`postgres.${ref}`&&u.port==='5432';
if(!['postgres:','postgresql:'].includes(u.protocol)||!(direct||pool)||u.pathname!=='/postgres'||!['require','verify-ca','verify-full'].includes(u.searchParams.get('sslmode')))throw Error('Unexpected DB target. Use the correct direct or session-pooler URI with TLS; transaction pooler is not supported.');
const query=sql=>{const p=spawnSync('psql',['-X','-qAt','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8',env:{...process.env,PGHOST:u.hostname,PGPORT:u.port||'5432',PGUSER:decodeURIComponent(u.username),PGPASSWORD:decodeURIComponent(u.password),PGDATABASE:'postgres',PGSSLMODE:u.searchParams.get('sslmode'),PGCONNECT_TIMEOUT:'15'}});if(p.status!==0)throw Error('Database preflight connection/query failed; check target, credentials and network.');return p.stdout.trim();};
const history=query("select to_regclass('supabase_migrations.schema_migrations') is not null")==='t';
const rows=history?new Set(query('select version from supabase_migrations.schema_migrations').split('\n')):new Set();
const marks=[['20261124000100',"to_regclass('public.organizations') is not null"],['20261124000200',"to_regclass('public.record_comments') is not null"],['20261124000300',"to_regclass('public.org_units') is not null"],['20261124000400',"to_regprocedure('public.apwms_provision_demo(uuid,jsonb)') is not null"]];
for(const [version,expr] of marks){const installed=query('select '+expr)==='t';if(installed!==rows.has(version))throw Error('Migration history does not match installed APWMS version '+version+'. Stop: have an administrator compare the full schema and register verified migration history before deployment. No automatic repair.');}
console.log('Target and baseline history verified. Continue with dry run.');

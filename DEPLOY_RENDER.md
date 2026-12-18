# Deploy AIKYAM APWMS to GitHub + Render
Use the existing Supabase project with its current data and Auth users. The application is one Node web service: it serves Vite's production frontend and the server-side employee invitation API from the same HTTPS origin. No new database, separate backend service, Edge function deployment or application-triggered Git push is required.

## 1. GitHub (new private repository)
Install Git and Node 24.24.0 (or use the compatible version specified in package.json). Extract the ZIP. In Windows PowerShell or VS Code terminal, cd to the extracted apwms-web folder (the folder with package.json and render.yaml).

```powershell
node -v
git --version
npm ci --include=dev
npm test
```

Create a private empty repository named `aikyam-apwms` at https://github.com/new (do NOT initialize it with a README or license). If the repository already exists, use its existing clone/main history rather than force-pushing this ZIP.

```powershell
git init -b main
git add .
git status --short
git diff --cached --name-only
git commit -m "Deploy AIKYAM APWMS to Render"
git remote add origin https://github.com/YOUR_GITHUB_USERNAME/aikyam-apwms.git
git remote -v
git push -u origin main
```

Replace the GitHub username/repo path with your actual repository URL. Confirm the staged list does not include real .env files, keys, local demo credentials, exports, node_modules or dist. Never use git add -f for secret files. Existing repo: pull and reconcile changes first. Do not use --force. Commit package-lock.json and render.yaml. The .env.example file is safe to commit; actual values belong in the Render dashboard.

## 2. Supabase
Keep the same project used by the local application. Obtain the HTTPS Project URL, anon/publishable key and server-only service_role key from the existing project.
- If the last guided-execution SQL has not been applied, apply `supabase/upgrade_v12_guided_execution.sql` after earlier workflow migrations. See README.md for the order. If already applied, do not re-run older migrations. Then apply `supabase/upgrade_v12_attendance_company.sql` for the attendance and company update.
- No SQL migration is required for Render hosting itself; the latest attendance/company application update DOES require the migration below. Never run a fresh schema or demo seed against a live DB. Back up before applying any missing SQL changes.

## 3. Render web service
Open https://dashboard.render.com/ and choose New → Web Service. Connect GitHub and select the private repository (authorize access to only this repository). Configure:

| Setting | Value |
|---|---|
| Name | aikyam-apwms (or available unique name) |
| Runtime | Node |
| Branch | main |
| Root Directory | blank, when package.json is at Git root |
| Build Command | npm ci --include=dev && npm run build |
| Start Command | npm start |
| Health Check Path | /healthz |
| Instance | Free with Resend, or paid with Google SMTP |
| Auto-deploy | On commit (if desired) |

Optional alternative: for a new service, use New → Blueprint and the included render.yaml; it defaults to a Free service with Resend HTTPS. Do not use both paths or create another service if you already have one. The built-in Render PORT is used automatically.

### Environment variables (Render → Environment)
Common:
```env
NODE_VERSION=24.24.0
HOST=0.0.0.0
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_ANON_KEY=YOUR_EXISTING_ANON_OR_PUBLISHABLE_KEY
SUPABASE_SERVICE_ROLE_KEY=YOUR_EXISTING_SERVER_ONLY_SERVICE_ROLE_KEY
VITE_ENABLE_DEMO_LOGIN=false
```
The VITE variables must be available during build and runtime. The service-role key must never have a VITE_ prefix. Do not enter placeholders as actual credentials.
`APWMS_APP_URL` defaults automatically to Render's external HTTPS URL. If using a custom domain, set it explicitly to https://your-domain.example with no path or query. Only set APWMS_ALLOWED_ORIGINS if you intentionally serve another trusted application origin. Do not copy a localhost production URL from your local .env.

Select ONE mail provider:
**Free Render (HTTPS):** Render blocks outbound SMTP ports 25, 465, 587 on Free. Verify a domain you own in Resend, add the DNS records shown by Resend, generate a sending API key and use a sender at that verified domain:
```env
APWMS_MAIL_PROVIDER=resend
RESEND_API_KEY=YOUR_RESEND_SENDING_KEY
APWMS_INVITE_FROM=hr@YOUR_VERIFIED_DOMAIN
```
The sender must be authorized by Resend. Do not use an arbitrary Gmail address or the test sender for actual employees. See https://resend.com/docs/dashboard/domains/introduction .

**Paid Render (keep Google SMTP):** use a paid instance if preserving the existing Google SMTP provider (ports 465/587 are permitted; port 25 blocked). Keep the same Google/Workspace email and app password used for the local application:
```env
APWMS_MAIL_PROVIDER=google-smtp
SMTP_USER=YOUR_EXISTING_GOOGLE_EMAIL
SMTP_PASS=YOUR_EXISTING_GOOGLE_APP_PASSWORD
SMTP_PORT=465
```
No Resend key is required for Google SMTP. To switch a Blueprint-created service to Google SMTP, also change the provider in render.yaml (or manage the service manually); otherwise a Blueprint sync can revert the provider. No automatic mail failover occurs, preventing duplicate invitations.

## 4. Supabase Auth production URL
After Render shows the assigned HTTPS URL, open Supabase → Authentication → URL Configuration. Set Site URL to the actual Render URL and add its root (with trailing /) to Redirect URLs; explicitly allow http://localhost:5173/ only if you still develop locally. If using a custom domain, enter that origin instead.
Set custom SMTP in Supabase Auth separately for password reset and confirmation emails, if not already set. Existing Google SMTP in hosted Supabase can remain if working; Render's outbound restriction does not apply to Supabase's own mail delivery. Do not expose SMTP secrets in the browser.

## 5. Test the live service
In PowerShell:
```powershell
$APP_URL = "https://YOUR_ACTUAL_SERVICE.onrender.com"
curl.exe "$APP_URL/healthz"
npm run invite:check -- "$APP_URL"
```
Expected health response: {"status":"ok"} (liveness only, not a database/email check). Invitation probe should return HTTP 401 when correctly configured: it verifies the server route without sending any email. HTTP 503 means missing or invalid environment config. First request on Free can take longer after idle; warm the home page and retry the diagnostic only.
Then use the real web URL:
- Sign in with the current Owner/Admin account.
- Check Employee, project RBAC, attendance, story/task hierarchy, sprint, and Kanban.
- Send exactly one test invitation to an authorized test employee address, confirm the public URL in the message, create password and verify employee role.
- Test Forgot Password on a test mailbox and confirm the redirect.
- Verify no credentials appear in the browser build. Check Render logs on errors. Free services may sleep after idle; do not treat the health check alone as proof of application functionality.

## 6. Later updates
From your original repo working folder:
```powershell
git status
git add .
git diff --cached --name-only
git commit -m "Update APWMS"
git push origin main
```
Render auto-deploys when enabled. Review Deploys and health status. Changes to VITE variables require rebuilding/redeploying. No GitHub Action or automatic SQL execution is configured.


## Existing deployment: apply the attendance and people update

1. Back up your existing Supabase database and apply `supabase/upgrade_v12_attendance_company.sql` in Supabase SQL Editor (only after the guided execution migration). This does not reset records, authentication or memberships. Do not re-run V10 or the baseline.
2. In your existing Git clone, copy the updated source files over the project (do not overwrite your local .env or .git folder). Review `git status`, stage only intended files, and push to your current branch. Render should auto-deploy. Use the same existing Render service.
3. On Render → existing service → Environment, remove a stale localhost `APWMS_APP_URL` or set it to the exact public HTTPS origin, for example `https://YOUR-ACTUAL-SERVICE.onrender.com`. No path or trailing query. Render's platform `RENDER_EXTERNAL_URL` is automatically trusted and becomes the default when the explicit URL is empty or a stale loopback. If you use a custom domain, set `APWMS_APP_URL` to that domain; add any other intentionally authorized exact HTTPS origins to `APWMS_ALLOWED_ORIGINS` (comma-separated, no wildcard). The browser Origin is never accepted as an arbitrary trusted email link destination. Keep the current mail provider and credentials.
4. In Supabase → Authentication → URL Configuration, set **Site URL** to the actual public Render/custom HTTPS origin. Add the exact root URL including trailing slash to Redirect URLs, for example `https://YOUR-ACTUAL-SERVICE.onrender.com/`. If you intentionally develop locally, keep that development URL in the allowlist separately, never as Site URL. Save changes. Supabase can fall back to its Site URL if the requested redirect is not allowed.
5. In Supabase → Authentication → Email Templates → Reset Password, use either the supplied `supabase/templates/recovery.html` (copy its HTML). This template uses the allowed RedirectTo and a token hash; the app presents a Continue securely action and verifies the token with Supabase before permitting password change. Or use the standard Supabase ConfirmationURL template, which is still supported by APWMS. Do not hardcode localhost or a legacy domain in the template. Turn off email-provider click tracking if it modifies secure Auth links. Keep existing Supabase Auth SMTP configured.
6. Save Render env changes/redeploy and request a **fresh** reset email (previous links do not change). Verify the real email destination is the public HTTPS application, then confirm the account can set a password and sign in. Send one test invitation to an authorized test mailbox and check its history. Verify self-checkout of an old open session, the register's original work date and stopped timer; review unusually long intervals in HR's register.

Example commands from the existing Git clone (CMD or PowerShell):
```
git status
git add .
git diff --cached --name-only
git commit -m "Fix attendance checkout and production employee flows"
git push
```
Do not commit any actual .env, private keys, database dumps or employee exports. The ZIP contains no production credentials. The local Windows Smart App Control Rollup block is a separate OS policy issue; Render builds on Linux.

### Existing service: Gmail sender via HTTPS (Render Free)
Direct SMTP is blocked on Render Free. The updated server supports `APWMS_MAIL_PROVIDER=gmail-api` using Google OAuth with the `gmail.send` scope. See [ENGINEERING_AND_MAIL.md](ENGINEERING_AND_MAIL.md) for exact environment variables and OAuth configuration. Explicit runtime provider settings in Render must be changed; updating source alone cannot change the service environment. Apply `supabase/upgrade_v12_engineering.sql` to the existing database before using Engineering & Quality.

# APWMS V12 — Engineering & Quality and invitation delivery
This is an additive update to the same application and Supabase project. Back up the database and apply **supabase/upgrade_v12_engineering.sql** once in the existing project's SQL Editor **after** the previous V12 migrations, including attendance/company. A fresh install applies all numbered migrations in order. Do not re-run the baseline schema against existing data. Do not replace previous migration files in a live database. The new migration is safe to apply again.
 
## Engineering workflow
- Development: annotate real task/story records with development disciplines (edit a work item), view per-discipline completion, and link repository branches, commits and pull requests manually. Repository activity does not automatically complete an item.
- Code review: create a draft with a linked work item, PR URL, and a separate reviewer from the project's engineering team; submit it (Requested), then the reviewer starts review or records an approval/change request. Review decisions preserve submitted evidence. Existing comments are available from the review record. Pending review or requested changes block completing a work item until approved.
- Testing & QA: QA lead, PM or admin creates a plan; make cases with ordered steps, expected results and story/requirement traceability; mark cases Ready and plan Active, then create a run with an environment and build. Every ready case is snapshotted at run creation, including its version and tester. Start the run, record each outcome and evidence, then complete it. A failure requires a linked bug or a reason why one was not raised. When a linked defect reaches Ready for Retest during an active run the result is marked Retest Required. Use a new run for retesting completed runs; their historical results remain locked.
- Bug & Defect: create a bug below a feature (including a linked test result from a story). Triage by team lead/manager/QA lead, fix, retest and close using guarded lifecycle. Employees may report defects in assigned projects, not triage them.
- Release & Deployment: create a unique version with planned date, target environment, notes, rollback plan and required test run. For production, choose a completed QA run, 100% applicable execution, pass rate at least 95%, no critical test failures and no unresolved blocker/critical bugs in the project. An independent QA lead records sign-off; submit for approval by a different manager/admin/owner. Record verification and deployment success/failure/rollback manually. Production gates are re-evaluated in the same database transaction at submission, approval and deployment.
- Permissions continue to use Supabase project access and role checks. Auditors are read-only; HR does not receive engineering views. Client sharing continues to use explicitly shared records.
- Existing test records appear under Legacy records; they are not silently converted. All new data uses existing records and existing audit/realtime subscriptions. No new repository, branch, or application environment is required.

## Scope boundaries
The implementation is the core manual engineering workflow using the existing schema, not a complete implementation of every specification item. P5 external repository/CI integrations, automated JUnit import, configurable per-project gates/SLA/business-hours calculations, attachment storage, custom environment management, multi-deployment event entities and automated deploy/rollback are not configured. Code references and evidence links are manually entered. Release production policy conservatively considers all open critical/blocker bugs in the project. Deployment status is a manually recorded result, not an external deployment API call.

## Render invitation error (Gmail over HTTPS)
Render Free blocks SMTP 25/465/587. Changing SMTP_PASS, port or restarting cannot remove that provider restriction. See https://render.com/docs/outbound-connections. Use the Gmail REST API over HTTPS or another transactional email API, or upgrade Render and retain Google SMTP.

### Gmail API — recommended for existing Gmail sender on Render Free
1. In Google Cloud Console create/select your organization's project. Enable Gmail API. Configure Google Auth Platform consent (Internal for eligible Workspace organizations, otherwise External according to organization policy); add the sender as an authorized user.
2. Create OAuth client credentials (Web application), registering the exact authorized callback https://developers.google.com/oauthplayground if using Google's OAuth Playground. In the Playground settings use your own OAuth client ID and secret, authorize only https://www.googleapis.com/auth/gmail.send using the sending mailbox, then exchange the authorization code for a refresh token. Do not share or commit the token. External OAuth apps in Testing usually issue refresh tokens valid only 7 days for Gmail scopes; use approved production/internal settings or renew the token as needed. See https://developers.google.com/identity/protocols/oauth2 and https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.messages/send.
3. In the existing Render Web Service → Environment set:
   - APWMS_MAIL_PROVIDER=gmail-api
   - APWMS_RENDER_PLAN=free
   - GMAIL_USER=your actual authorized Gmail/Workspace address
   - GMAIL_CLIENT_ID=your Google OAuth client ID
   - GMAIL_CLIENT_SECRET=your Google OAuth client secret
   - GMAIL_REFRESH_TOKEN=your sender's OAuth refresh token
   - APWMS_APP_URL=https://your-actual-service.onrender.com (or your custom HTTPS origin). Default is Render's platform-provided URL.
   - Retain existing Supabase project keys and any required exact allowed origins. Never prefix server secrets with VITE_.
4. Save environment and deploy the new code. For Gmail API do not use SMTP_PASS as a refresh token. Check the invitation history before resending an existing pending invitation. A provider-accepted API response is not a guarantee of inbox delivery.
5. For paid Render/local SMTP use APWMS_MAIL_PROVIDER=google-smtp and existing Google app password settings. For HTTPS Resend use APWMS_MAIL_PROVIDER=resend, RESEND_API_KEY and verified APWMS_INVITE_FROM. The auto provider selects configured Gmail API first, Resend next, and never auto-falls back after uncertain delivery. Render configuration overrides values from local .env when set.

### Forgot password
The existing client sends the browser's HTTPS origin; set Supabase Authentication → URL Configuration Site URL and Redirect URLs to the real production HTTPS root (including trailing slash), not localhost. Apply the included supabase/templates/recovery.html template as Reset Password if it is not already installed. Supabase password-recovery email is separate from APWMS invitation transport. Test using a NEW recovery email (old links cannot be rewritten). https://supabase.com/docs/guides/auth/redirect-urls

## Existing Render service
Keep the same GitHub repository and Supabase project. From project root run npm ci --include=dev, npm test, npm run test:db, npm run test:ui, npm run test:people-ui, npm run test:engineering-ui, and npm run build. Render build command: npm ci --include=dev && npm run build. Start: npm start. Health: /healthz. Commit changed source and push to the existing deployment branch. Never commit .env or node_modules. No automatic SQL execution or GitHub push is performed.

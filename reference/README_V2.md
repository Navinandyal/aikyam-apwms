# AIKYAM APWMS — interactive web workspace (v0.2)

React + Vite (Node.js development/build runtime), Supabase Auth and PostgreSQL. No separate Node API server is required: Supabase PostgREST exposes the guarded SQL RPCs. The supplied HTML is included unchanged in `reference/original-prototype.html` for comparison. The live app is a fresh React implementation, not an iframe or localStorage simulation.

## Upgrade from v0.1 (keep your existing records)

1. Back up your Supabase database and copy your existing `.env` to this new project folder. Do not copy your `node_modules` or the old `src` folder. Do not rerun `schema.sql` against an existing installation.
2. Open Supabase SQL Editor and run `supabase/upgrade_v2.sql` once. It is additive and rerunnable: it adds scoped discussion comments and enables the required Realtime publications. Existing tables and records are not replaced or deleted.
3. In the new project terminal run `npm install`, `npm run dev`. Sign in with your existing account. Existing roles, projects and records are loaded from Supabase.
4. For password reset, set the Supabase Authentication → URL Configuration Site URL and add the exact frontend URL (for example `http://localhost:5173/`) to Redirect URLs. Set the real HTTPS production URL when deploying. Configure a suitable SMTP service for production email delivery.
5. Confirm your project data, permissions, Realtime updates in two browsers and comments using `tests/UAT.md` before using real employee data. No demo seed is needed for an existing database.

## What's new in V2

- Removed the entire duplicated top project selector and tabs. Project selectors now appear within project-related modules and record forms. New Project remains in Project Management.
- No sidebar item numbering; expandable/collapsible category buttons with permission-filtered submenus, a scrollable but scrollbar-hidden sidebar, and a mobile drawer.
- Redesigned navy/slate workspace, light top bar, dashboard, project cards, search, status/assignee/project filters and My records filter.
- Drag-and-drop Kanban for tasks, with a status selector for touch/keyboard use. Both write through the guarded `save_record` RPC; stale versions and invalid changes are rejected by the database.
- Realtime invalidation on permitted INSERT and UPDATE events; all displayed data is re-read through RLS. A 15-second visible-tab polling fallback and focus refresh handle missed events and membership removals. The connection badge denotes subscription status, not proof that every table is configured. This client-side refresh design is for pilot-sized datasets, not the full 50,000-user production target.
- Real password recovery, change-password form, personal account information and clickable notification records.
- Database-backed comments on projects, tasks, requirements, bugs, tests, development and code reviews. Client and Auditor roles cannot read or post internal comments. Comments are append-only for the app and use the same record scope. The latest 100 comments are shown.
- Quick submission and approval actions; existing guarded SQL rules remain authoritative.
- AI placeholder is hidden from navigation until an integration is configured. No AI provider or artificial dashboard data is required.

## 1. Quick start (Windows PowerShell)

Prerequisites: Node.js 20+ (22 LTS recommended), npm, internet access, a new Supabase project. Do not run the schema in an existing production database; it creates generic public table names. Supabase Free is suitable for initial development subject to its current limits.

1. Extract the ZIP, open the `apwms-web` folder in VS Code, and open a terminal there.
2. Create a project at https://supabase.com/dashboard . In its **SQL Editor**, open a new query, paste the entire contents of `supabase/schema.sql`, and run once. It is transactional, not intended to be rerun after a successful install. Next, run `supabase/upgrade_v2.sql`.
3. In **Authentication → Users → Add user**, create the first owner's email and a strong password. Confirm the email when creating the user (or complete email verification). In Authentication settings, disable public signups for internal use; accounts are provisioned by your administrator. Do not create a second organization for ordinary employees.
4. Find the project URL and publishable/anon key under **Connect / Project API settings**. Do NOT use the service_role or secret key in the web app.
5. Run:

```powershell
Copy-Item .env.example .env
notepad .env
npm install
npm run dev
```

Set the two variables in `.env` before running Vite:

```dotenv
VITE_SUPABASE_URL=https://your-project-ref.supabase.co
VITE_SUPABASE_ANON_KEY=your-publishable-or-anon-key
```

6. Open the URL printed by Vite (usually http://localhost:5173). Sign in using the owner account. Click **Create organization** once. It creates the tenant and owner membership.
7. For a clean demo, optionally copy `supabase/seed_demo.sql` into SQL Editor and replace the all-zero UUID with your NEW EMPTY demo organization's ID (Table Editor → organizations). Run the script. Refresh the app. It creates APWMS Platform, SIF Guru, VEGA, GreetSync, phases, sprints, task trees, QA cases and bugs. These are explicitly synthetic. Do not seed actual operations. Otherwise create a project and sprint through the UI.
8. To add employees, create their accounts in **Authentication → Users** first. In the owner session, open Employee Management → Add / update membership; enter the matching email, role, department, designation and manager. Open Project Management → Team and assign them to projects. A QA account can receive QA-lead authority via the checkbox. Sign out and sign in as the employee to verify actual permissions. No role switcher bypasses auth.

Linux/macOS: `cp .env.example .env`, edit with your preferred editor, then the same npm commands.

## 2. Role example

Create separate accounts for Owner, Admin, HR, PM, Lead, Dev, QA, Employee, Client and Auditor as required. Assign the Dev and QA reporting manager to Lead. Assign the Lead, Dev, QA and PM to a demo project. Create a sprint before filing a bug. QA bug form selects project first and loads only that project's sprints. Client must be assigned to the project AND have both the project and the specific record explicitly shared. Client has read-only access. Auditor has read-only audit and permitted operational records. Leave/performance reasons are restricted to own records, direct reporting manager and HR. The role matrix is a conservative planning baseline, not the final detailed PDF authorization catalogue. Directory fields are work identity metadata available to internal users for assignment; Employee Management view limits personal views. Direct-manager scope only, not full recursive chain. HR can manage Employee, Dev and QA memberships only; Owner can assign Admin; no owner transfer or self-role escalation. Conditional grants are limited to explicitly implemented cases.

The approval flow is intentionally simple: create Draft (or initial status), save, reopen and choose Submitted, then sign in with a different authorized reviewer. Daily/time approvals require the designated Lead reporting manager. Owner/Admin are viewers for daily/time per supplied matrix. Owners and Admins approve releases, PMs manage them; developer records their own releases if assigned. QA Lead may close/reject/mark duplicate bugs; QA may retest. No self approval. Approved/submitted records are locked; there is no post-approval correction workflow in this starter. Release approval checks open critical/blocker bugs; it is not an actual deployment service.

## 3. What is implemented

- Responsive navy/cyan workspace, sidebar, mobile drawer, collapsible sidebar, local project filters and redesigned dashboard.
- Real Supabase sign-in and session, tenant provisioning, membership lifecycle, role matrix, project team assignments.
- Role-aware navigation; read policies on all app tables and server-side guarded write RPCs; optimistic version checks, immutable-to-client audit and in-app notifications.
- Project register/portfolio, weighted phase progress with gate cap, requirements, work items with parent relationships (bugs are tracked in the dedicated QA module to avoid bypassing its guards), sprints, list and Kanban view.
- Daily work, manual time/attendance records, basic leave with overlap check, development records and PR links, test cases/results, QA bug form with project→sprint dropdown and status guards, release register with approval and rollback evidence.
- Basic document URL register, discussion/announcement records, human-review records, scoped dashboards, CSV exports, settings matrix, audit and notifications.

## 4. Not implemented / production gaps

This is a simplified functional starter aligned to the condensed matrix and prototype, NOT the full 101-page specification or the 133-table production baseline. The AI screen is hidden from navigation (no provider connected). Missing or simplified: full employee profile / private HR attributes, normalized departments and calendars, statutory leave quotas/holiday calculations, timer and timesheet reconciliation, correction/revision workflow, baseline and full dependency graph, all exact SDLC/QA gate rules, full rich collaboration (basic record comments are implemented in V2), attachment upload/version storage (external document/evidence links only), scheduled exports/PDF/XLSX, email reminders, large-scale realtime architecture, Git/CI/HRIS connectors, formal performance cycles, full 14-role model, MFA/SSO/SCIM, retention/DSAR, recovery/backup automation, deployment automation and performance hardening. No payroll, native app or telemetry. Current dashboard loads visible rows with pagination into browser; production needs server-side aggregates and scoped search. Approval authority uses a direct manager rather than the complete chain. The SQL schema is a compact starter and must be migrated/reviewed before adding production features. Do not store sensitive real HR data or offer as a commercial SaaS until access control, database, legal/security reviews and operational tests pass.

## 5. Tests and build

```powershell
npm test
npm run build
npm run preview
```

`npm test` uses Node's built-in runner; no install is needed for logic/contract tests. It verifies matrix parity, sample calculation, basic status transitions, CSV escaping and presence of RLS/guards. It is NOT a live authorization test. This package was authored in an offline environment: JSX was syntax-parsed and Node tests run; dependency installation failed with npm registry DNS error (EAI_AGAIN); Vite build, browser testing and Supabase SQL execution were unavailable. The 13 local tests include five static V2 contract checks; they are not end-to-end tests. Follow `tests/UAT.md` on an isolated project before using real data.

To deploy the web app, run `npm run build` and serve `dist/` on any static HTTPS hosting service. Set the two public Vite env variables at build time. Configure allowed Supabase Auth site/redirect URLs appropriately. Never publish `.env` with secret keys or use a service-role key client-side.

## 6. Structure

```
apwms-web/
  src/config.js           role matrix, form catalogue, metrics
  src/main.jsx            React app and UI workflows
  src/workspace.jsx       Responsive navigation, boards, account and comments
  src/style.css           responsive visual system
  supabase/schema.sql     schema, RLS, RPCs, guards, audit
  supabase/upgrade_v2.sql additive comments + realtime migration (run after schema)
  supabase/seed_demo.sql  optional demo data
  tests/                 local contract tests and UAT guide
  reference/             original supplied HTML
  .env.example           public Supabase config placeholders
  package.json           dependencies and npm scripts
```

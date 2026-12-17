# V3 live acceptance checklist — NOT EXECUTED
Apply migration to an isolated copy with a test Owner, Admin, HR, PM, SM, Lead, Dev, QA Lead, QA Engineer, UX, Employee, Client and Auditor; a second tenant must be present. Never use production credentials for this test.

| Area | Test / required result |
|---|---|
| Migration | Existing V2 projects and membership records remain; normalized departments and designations match originals. New verified owner receives OW. |
| Org | Owner saves identity; HR read-only; Client and non-members denied; region metadata does not claim migration of hosting. |
| Hierarchy | Create nested departments and teams; reject self/cyclic parent and cross-tenant parent or inactive head. Reject manager cycles and cross-tenant references. |
| Allocation | Add 60% and 50% in two teams; warning 110%; reject >100% single allocation. Archive referenced team denied. |
| Membership | Owner changes Dev to QA Lead; QA lead authority applies, no self escalation, Admin cannot create Admin/Owner, HR cannot change roles. Verify old save_member RPC denied. |
| Invitations | Generate for verified email, reject wrong email, accept once, reject replay, expired and revoked token. Do not attach an existing login silently. |
| Lifecycle | Suspend member and confirm direct API access denied from old logged-in tab; reactivate. Offboard with replacement and check old records retained. Reject offboard with submitted daily/time approvals. |
| Directory | PM sees assigned colleagues, Lead sees direct reports/team, Dev sees own/assigned project colleagues; client only own membership for auth, no directory. |
| Profile | Test RPC directly with each role, restricted HR data not exposed to others, verify self-edit allowed fields only. Confirm direct table reads/writes denied. |
| Skills | Add known skill, reject invalid proficiency, verify with manager/HR not self, propose and approve skill. Cert issue/expiry ordering and expiry indicator. |
| Policies | Reject unauthorized mutation, unknown key, wrong value, concurrent stale version, enabled AI/SSO/telemetry. Audit saved policy. |
| Multi-tenant | Attempt all org_* RPCs and direct reads with other tenant ID, including team/employee/skill references. No cross-tenant leakage or write. |
| UI | 360px, tablet, desktop, keyboard and sidebar tests; verify mobile controls, form errors, stale role changes, org switching and invite login. |
| Regression | V2 project creation, task board, comments, QA and reports continue functioning. |

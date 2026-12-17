# V6 test handover

Executed locally: `npm test` (see local-test-results.txt), JavaScript/JSX parse (syntax-results.txt), Node script syntax. No browser or live database is available. No successful login or migration has been demonstrated in this environment.

Before pilot use: restore a staging backup, apply upgrade_v6.sql, install dependencies, build, provision dedicated demo accounts, run `npm run demo:check`. Use browser UAT on desktop/mobile. Verify the following with both authorized and unauthorized accounts:

| Screen/flow | Expected positive and negative checks |
|---|---|
| Login/recovery | 13 actual logins, incorrect password rejected, sign-out clears state, reset with real test mailbox, account inactive denied |
| Organization | profile save, duplicate slug, invalid timezone, read-only HR/auditor |
| Departments/teams | create/update/archive, duplicate names, parent cycles, invalid allocation, cross-tenant denied |
| People | invite acceptance, wrong email, expired token, role/manager change, self-manager denied, suspension and offboarding |
| Profile/skills | confidential fields scoped, invalid phone/level, certificate expiry ordering |
| Policies/calendars | working days, quotas and invalid JSON, unauthorized mutation denied |
| Projects/phases/requirements | unique project key, missing dates, gate approval and invalid transitions |
| Work items/sprints | create, assign, edit, drag/drop, parent cycle, cross-project sprint, stale version, queries |
| Daily/time/leave | valid dates/minutes, over-capacity, overlapping leave, reviewer approval, self-approval denied |
| QA/bugs/release | test evidence, fix/retest guards, release approval and deployment evidence |
| Documents/discussions | valid HTTPS links, comment persistence, unauthorized project access |
| Reports/audit/notifications | reconciled scoped results, safe CSV, immutable audit, recipient-only notifications |
| Performance | HR human rating and employee self-assessment, peer access denied |
| Realtime | two browsers reflect authorized updates, tenant switch and sign-out clear data |
| Responsiveness | 360px, tablet, desktop; keyboard navigation; no inaccessible hidden controls |

Known gaps remain in README. Do not declare full enterprise or production readiness from static tests. Demo credentials are not production credentials. Do not run mutation checks against real employee data.

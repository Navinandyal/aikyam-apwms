# Delivery Studio — live acceptance checks (not executed)

Use a disposable Supabase project or local instance. Record actual outcome, actor, evidence and failures. Do not approve production until all enabled scope is verified.

| Scenario | Expected |
|---|---|
| Fresh migration | All five SQL migrations execute without errors; schema matches UI fields |
| Existing V4 upgrade | No existing records lost; stable display numbers assigned |
| Demo provisioning | 13 independent real auth accounts, one isolated demo org, no bundled passwords |
| Role logins | Each account signs in independently; role-specific dashboard and menu, no role switcher |
| Owner & admin | Configure organization, department, designation, teams; restrictions on changing owner |
| HR | Access approved employee functions, no project work-item mutations |
| Developer | Read assigned-project tasks; update allowed work; own daily update and time |
| Scrum Master | Manage assigned project sprint; no unauthorized project edits |
| QA Engineer / Lead | Test and report bugs; test existing workflow transition permissions |
| Client | Only explicitly shared objects; no unshared work, personnel or audit data |
| Auditor | Read-only records and approved audit data; mutations rejected |
| Separate tenant | Direct REST, RPC, comments, saved queries and Realtime cannot reveal other tenant |
| Personal query | Save, reopen, delete; cannot read/delete another person's query via direct API |
| Board | Move allowed item; second browser sees update; conflicting stale edit rejected |
| Hierarchy | Parent/child persisted, cycles rejected; correct nesting after reload |
| Sprint | Assign work to a sprint in same project; different-project sprint rejected; leaf remaining hours correct |
| Filter state | Edit and return to same board and filters; queries contain no executable SQL |
| Responsive | Check 360, 768, 1280 widths; side menu opens/closes; table horizontal scroll contained |
| Auth recovery | Configured verified real mailbox gets reset; no credentials logged |
| Suspend/offboard | Revoked membership cannot read/write organization records; data remains attributed |
| Approval | Direct manager approves submitted daily/time records; self-approval denied |
| Production | npm run build, test served bundle, restore DB backup, document remaining compliance issues |

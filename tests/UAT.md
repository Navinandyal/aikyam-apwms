# Live Supabase / browser acceptance checklist (not yet executed)

Use a new disposable project and two different organizations with distinct users. Create users in Supabase Auth and provision memberships from owner sessions. Use a browser and test raw Supabase API calls with each user's token; never test only hidden navigation.

| Scenario | Expected |
|---|---|
| Anonymous SELECT / RPC | Denied |
| Tenant A user selects Tenant B records by guessed UUID | No rows |
| Tenant A user calls save_record with Tenant B org | Forbidden |
| Direct insert/update/delete to records via PostgREST | Denied |
| Developer tries changing own role | Denied |
| PM creates project and assigns member | Persists after reload |
| Dev unassigned project | Invisible; write denied |
| QA chooses project then sprint | Dropdown contains only that project's sprints |
| QA submits bug with sprint from another project using raw RPC | Rejected |
| QA tries New → Closed | Rejected |
| Dev tries retest/closure | Rejected |
| QA without lead flag tries closure | Rejected |
| Dev submits daily update; designated Lead approves | Approved and locked |
| Same account submits and approves | Rejected |
| Approved record edit | Rejected |
| Invalid dates, negative minutes, aggregate >1440 | Rejected |
| Overlapping submitted/approved leave | Rejected |
| Non-manager queries another user's leave or performance | No rows |
| PM tries approve release with open critical bug | Rejected |
| Client project assigned but not shared | Invisible |
| Project and record shared to assigned Client | Read-only, visible |
| Auditor attempts mutation | Denied |
| Two users update same version | Second rejected; reload needed |
| Attempt cycle in task parent hierarchy | Rejected |
| Audit history direct modification | Denied |
| Notifications queried as other user | No rows |
| Reload / logout / login | Data persists and identity scope refreshes |
| Phone 360px, tablet 768px, desktop 1440px | Navigation and forms usable; wide tables scroll |
| Network disconnect | Error visible; no false save success |
| Build and deployment | Vite build succeeds; HTTPS host serves app |

Capture evidence and fix every failed security case before using real data. Review the SQL functions with a PostgreSQL/Supabase engineer. This checklist is not proof of production readiness.


## V2 additional acceptance checks (not executed here)

Use an isolated Supabase project and at least two authenticated users. Run the schema and V2 migration first.

| Check | Expected outcome |
|---|---|
| Desktop sidebar | No item numbers or visible scrollbar; all sections scroll and expand/collapse independently. |
| Header | No duplicate project strip/tabs on any page. |
| Mobile 360/390/768px | Drawer opens/closes; no page-wide horizontal overflow; table and Kanban may scroll internally. |
| Project cards | Project Management → Cards opens actual project records; work items link filters to the chosen project. |
| List filters | Project, status, owner, Mine, text and Clear return actual authorized rows. |
| Board | Owner creates task, assigns developer; developer moves allowed task via drag/drop or status selector; database and second browser update. |
| Concurrency | Two editors save same version; second mutation fails with version conflict and can reopen current record. |
| Realtime | Two browsers, same project and valid scope: update title/status or add comment; observe update after event or fallback within about 15 seconds plus query time. |
| Membership removal | Remove another account's project membership; after reload/poll restricted rows disappear, open editor closes, write RPC denies access. |
| Discussion | Post comment, verify stored row and owner notification, verify both users see it. |
| Discussion isolation | Client, Auditor, unrelated project member, and user from other tenant cannot select protected comments or call add_record_comment successfully. |
| Login | Valid credentials succeed, invalid credentials show error, sign-out clears workspace, no account role switcher. |
| Recovery | With Auth redirect URL and email delivery configured, request link, open recovery form, set password, log in with new password. |
| Account | Verify name/role from membership and change-password confirmation validation. |
| Upgrade | Existing records remain after running upgrade_v2.sql twice. |

Local checks in tests/v2.test.mjs are static contract checks only. All browser, real SQL and Auth tests above are pending.

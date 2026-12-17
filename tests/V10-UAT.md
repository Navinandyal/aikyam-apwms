# V10 manual/live verification checklist

**Not executed against a live Supabase instance.** Use a disposable test tenant with actual owner, admin, HR, manager, employee, QA, client and auditor logins and a second tenant. Configure mail through the Node server and a test verified sending domain. Apply V10 migration after V9. Tests in `v10.test.mjs` run logic, actual local HTTP missing-configuration behavior, mocked email delivery and source contracts, not real database/RLS/browser flows.

| ID | Scenario | Expected |
|---|---|---|
| W01 | Employee selects Attendance | Own calendar, working status and clock visible; no other employees unless direct reports |
| W02 | Employee checks in twice, including parallel browser tabs | Exactly one check-in; second rejected by database guard |
| W03 | Check out, reload page | Correct server timestamp, completed duration, no duplicate punch |
| W04 | Owner/HR views attendance date and month | Counts reconcile to authorized employee rows, filters and CSV; missing is not marked absent |
| W05 | HR marks confirmed absence, corrects check-in/out | Reason required, audit and notification; no self correction |
| W06 | Client or suspended user calls workforce RPC directly | Denied; no data |
| W07 | Other tenant invokes snapshot/mutation with known employee UUID | Denied/no cross-tenant exposure |
| W08 | Auditor tries check-in/leave/review | Read-only; mutations denied |
| W09 | Employee submits full-day leave with holiday/weekend | Working days exclude non-working dates; covered dates frozen |
| W10 | Employee submits blank reason, reversed date, overlapping dates, multi-day half day | Validation errors both UI and direct RPC |
| W11 | Manager reviews own and another manager's leave | Denied; only direct reports; HR override permitted |
| W12 | Manager approves or rejects with mandatory rejection reason | Decision once only; employee notified; private reason unavailable to unrelated viewers |
| W13 | Approved leave displayed on attendance and taken summary | Working-date overlay; annual taken counts elapsed covered days only |
| W14 | Approve leave against existing full-day presence | Reject until records reconciled |
| W15 | Owner/HR/employee apply own leave | Approval routes to reporting manager / HR; Owner/Admin fallback only without active manager; no self approval |
| W16 | Client attempts direct workforce table read | No table access; RPC scope only |
| W17 | Location disabled, attempt location payload via RPC | Rejected; no browser prompt |
| W18 | Authorized owner enables location; employee opts in | One-time approximate coordinates on action; no continuous capture; self/HR visibility only |
| W19 | Employee denies geolocation permission | Clear error, retry without optional location |
| W20 | Verify two roles in separate browser tabs | Approval visible after refresh/poll; no session cross-contamination |
| W21 | Old attendance or leave record exists | Read-only history preserved; excluded from V10 totals; new leave overlap with submitted/approved legacy record blocked |
| W22 | Performance navigation, direct screen guard and role matrix | Performance screen not visible; historical data retained |
| I01 | No server email secrets | Structured configuration error, no pending invite created |
| I02 | Correct server configuration, invite test employee | Branded email; Sent state only after provider accepts, accept email token, set password, login, Accepted status |
| I03 | Unauthorized actor calls `/api/employee-invite` | Denied before administrative Auth/email operation |
| I04 | Provider rejects | Delivery failed status, no automatic resend |
| I05 | Invalid origin or expired JWT | Structured error, no invite |
| I06 | Production build + Node server behind HTTPS | App and invitation API same origin; `.env` and server source unavailable; recipient-facing URL reachable |
| U01 | 360px, tablet and desktop browser widths | Cards, calendar and forms fit, horizontal table scrolling, keyboard interaction |
| U02 | Refresh existing authenticated session | Existing animated bootstrap and session restoration |

Known boundaries: V10 location is optional and conflicts with the original PDF's no-geolocation rule; enable only after explicit owner/privacy review. No GPS verification or login telemetry. Attendance is check-in/out, not Auth session duration or proof of productivity; no break deductions. New totals are V10 only, excluding historic legacy rows; annual quotas, leave accrual, payroll, retroactive leave adjustment/approval, automatic absence derivation, timesheet/leave capacity coupling and full multi-level delegation remain future scope. Calendar snapshot is intended for internal pilots; load-test large tenants before production. Historical former employee records retained in the DB but excluded from active directory totals. No GitHub automation.

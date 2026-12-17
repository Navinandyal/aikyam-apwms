# V7 acceptance checklist — run on a disposable Supabase instance

Local unit and source contract tests are recorded in local-test-results.txt. These do not replace the following browser and database checks. Do not run against production data. Use the existing 13 provisioned test roles.

| Workflow | Expected behavior | Live status |
|---|---|---|
| Refresh authenticated tab with slow network | Initial branded animation, no Retry/Sign out flash; correct workspace after response | Pending |
| Refresh while temporarily offline | Loading/reconnect message; automatic retry after network returns | Pending |
| Sign out / expired session | Normal login when auth confirms no session | Pending |
| Suspended or unassigned user | Explicit access unavailable after membership read succeeds | Pending |
| Switch organizations during requests | No data from old organization displayed | Pending |
| Organization setup | Seven types in selector; unsupported settings not visible | Pending |
| Create department and team | Persist and reload; child uses same-type parent; duplicate names rejected | Pending |
| Hierarchy | Parent/manager cycles rejected by UI and RPC | Pending |
| Create designation/location | Persist and assign to employee; role constraints respected | Pending |
| Work schedule | Select weekdays; invalid/duplicate days rejected; new calendar inherits saved days/capacity | Pending |
| Holiday calendar | Add/remove real dates; duplicate and invalid dates rejected at API boundary | Pending |
| Archive referenced entity | Block until active references reassigned | Pending |
| Team allocation | Validate 0–100 per allocation and warn total >100 | Pending |
| People profile | Edit permitted fields, clear optional values, verify confidential fields restricted | Pending |
| Invitations/lifecycle | Verify email-bound invite, role assignment, suspension, offboarding and no self-escalation | Pending |
| Skills and certificates | Valid category, 1–5 proficiency, date order, evidence link; manager verification | Pending |
| All other operational modules | Run V6-UAT and STUDIO-UAT workflows and test invalid input as each role | Pending |
| Time & attendance | Switch entry type, only relevant fields shown; optional blanks accepted, wrong times rejected | Pending |
| Approval | Existing submitted legacy row retains payload when approved/rejected | Pending |
| Real-time refresh while typing | Current form remains stable; confirm changes are not lost | Pending |
| Mobile and keyboard | 360px, 768px, desktop; tab through form controls; reduced motion | Pending |
| Security | RLS negative tests for all roles, direct RPC attempts, cross-tenant record IDs | Pending |

Known scope: no full policy execution, no automatic notifications/email, no advanced role model; existing starter functionality retained. SQL migration must be verified on a staging copy before production. No live credentials were available in authoring environment.

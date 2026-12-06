# Local approved QA grant operator

Base: `d5144c0d381930dcc53dfcd052670dd00b0bf341` (Control).
Risk: **HIGH**, existing audited entitlement mutation. Source preparation only;
no grant, browser/authentication, deployment, backend change or role change.

The owner-approved operation is
`CV-LIVE-FUNCTIONAL-ADMISSION-20261206-01`, Option A. Its exact source inputs
come from [the decision packet](https://github.com/stevebattmanersby/curavult-app/issues/100#issuecomment-7462765415)
and [CV03's conditions](https://github.com/stevebattmanersby/curavult-app/issues/100#issuecomment-7463352243).
Only Family, expiry `2026-12-13T19:00:00Z`, audit reason
`Owner-approved synthetic functional testing`, and that request ID as ticket
are exposed. No email, actual target UUID, operator UUID or token is in Git.

## Scope and existing authority

- `lib/nav.dart`: one unlinked child route `/billing/approved-qa-grant`.
- New operation/page and focused offline tests; this decision record.
- Existing `AdminAuthStore`, owner/billing RBAC, SDK session/MFA and
  `ControlSupabaseClient` are reused without changes. Server
  `admin_grant_complimentary_plan` remains the sole mutation and authorization
  boundary. No generic Change plan, direct table write or fabricated claim.
- Route and operation require explicit `CV_LOCAL_APPROVED_QA_GRANT=true`,
  debug web, HTTP loopback origin, and a valid privately supplied
  `CV_QA_GRANT_TARGET_UUID` compile define. There is no target text field or URL
  parameter. Parent/root owns private configuration and any later build/run.
- No sidebar, automatic grant/revoke, retry/reset, default-enabled feature or
  changes to ordinary Control behavior. Nonlocal/release/default builds do not
  register the route. No dependency or backend/schema change.

## One attempt and uncertainty

The button synchronously fences repeated clicks, checks existing authorization
and current SDK AAL2, then persists and reload-verifies only constant public
request-ID key `control.CV-LIVE-FUNCTIONAL-ADMISSION-20261206-01.attempted` with
boolean `true`. Any existing value, unsupported/failed persistence or malformed
marker prevents dispatch. Actor/role/AAL are checked again after persistence.
No target or actor identifier is persisted. There is no automatic clear.

SharedPreferences is **not atomic across tabs**. Root must control exactly one
browser/writer and immediately reconfirm private identity, zero unrevoked grants
and no competing writer before submitting. The checkbox records that manual
preflight; it creates no server authority or global compare-and-swap guarantee.
Browser storage clearing/origin changes are not a safe retry mechanism.

One RPC is bounded by 20 seconds. Timeout, transport/persistence failure,
disposal/actor change, multiple rows, wrong identity/plan/expiry or malformed
response becomes terminal uncertainty. Late completion does not restore the
button. A matching single response is only **observed**, pending root's separate
read-only grant/audit reconciliation. The RPC does not return the audit reason
or ticket; the UI cannot prove those persisted from its response alone.

No raw exception, request, response, identifier or credential is logged by these
new files. Existing auth diagnostics are inherited; root must not collect or
publish raw authentication console output. No automatic cleanup/revoke can
supersede a later grant. Any early revocation remains a separate reviewed action
after matching the current identity/ticket.

## Validation and remaining gates

Focused offline operation tests cover fixed arguments, owner/billing and AAL2
denials, missing private/local configuration, no preflight, intent failure,
concurrent clicks, actor change, malformed response, timeout/late completion,
terminal refusal, and public-only persistent marker. No SQL or live call is
part of these tests. Formatting, changed-file analysis and diff-check accompany
the exact source checkpoint; no application build or launch is performed here.

Independent exact-head source review, applicable CV03 disposition, fresh root
preflight and direct owner operational scope are required before execution.
No source result proves live server authorization, audit/grant state, production
readiness or release/merge/deployment permission. Rollback is to omit this local
route/build; it must never revoke a grant automatically.

# Authoritative outbox adapter: source prerequisites

Reviewed scope: `CV-CONTROL-OUTBOX-DISPOSABLE-01`, scope commit `02ccd4c84da17febc5da8f2edbdd770b6af722fc`, design parent `bd2e759e556a48be9fb8b1e51c114422ea567e29`. Owner approval is recorded in [issue 22](https://github.com/stevebattmanersby/curavault-control/issues/22#issuecomment-7442914629); the exact-design independent gate passed in [the subsequent review](https://github.com/stevebattmanersby/curavault-control/issues/22#issuecomment-7442929132). These authorize the bounded source and disposable proof, not a live mailbox, production action or a different authorization design.

## Source evidence at the approved base

The approved design states "Use the existing case ID" at `docs/support-inbox/AUTHORITATIVE_ADAPTER_DESIGN.md:8`, requires current case access in reserve and claim at lines 17–18, and requires a signed `session_id` plus authoritative session record at line 23. Its synthetic protocol represents a `caseId`, but it does not identify a real case table or case-access predicate.

Search scope: tracked tree at exact `02ccd4c84da17febc5da8f2edbdd770b6af722fc`, using `git grep` for `support_cases`, `support_case`, `case_id`, `caseId`, case-access patterns, `auth.sessions`, `session_id`, session revocation and validity; `docs/**` and `tool/support-inbox/**` were excluded from the implementation-primitive search and inspected separately for design and synthetic evidence. The corresponding implementation roots `lib`, `supabase` and `worker` were also searched. Matches outside those excluded paths are operational support-session references, unrelated billing checkout session IDs, or mock/UI sign-out flows—not a located mailbox case/access or current-session authority. Search absence is not proof of absence under differently named external systems.


- `supabase/migrations/20260612230013_20260612_create_control_site_admin_tables.sql` defines `admin_users`, `is_active_admin`, `current_admin_role` and operational `admin_support_sessions`. Those session rows refer to target users and operational status; they do not define a mailbox case or an Owner-to-case access boundary.
- `supabase/migrations/20260915160930_harden_admin_audit_log_insert_roles.sql` checks an AAL2 claim and active admin roles for the general audit path. It is not the private transition ledger required to attest the outbox state.
- A source search in `lib`, `supabase` and `worker` found no mailbox support-case table or case-specific access predicate and no `auth.sessions`/signed `session_id` validity check. This conclusion is about repository source at the approved base; it makes no claim about an uninspected live schema or external service.
- `tool/support-inbox/contract.cjs` describes its actor fields as synthetic assertions. `outbox-restart.test.cjs` is a disconnected SQLite witness. Neither provides the actual server/session authority, a case-access implementation or the approved Postgres transaction/grant path.

## Implementation dependency

The accepted design requires an existing case identifier and current case access, as well as a trusted check that the bound signed session is still authoritative at reserve and claim. The reviewed source does not identify either primitive. Before implementing an adapter that claims those guarantees, the integration owner and independent architecture reviewer must identify the approved source of case identity/access and an implementable, least-privilege authoritative session-verification boundary. Do not equate AAL2 token claims alone with a still-active session, treat caller-provided fixture assertions as authority, or silently repurpose operational support-session records as mailbox cases.

The approved implementation also requires a private transition ledger coupled transactionally to the outbox state and a final dispatch boundary with generation fencing. Existing general audit records cannot attest those transitions. No authoritative adapter or corresponding database/runtime proof has been implemented in this checkpoint.

## Disposable proof preconditions

Once the source dependencies and implementation are independently reviewed, execute only against a newly task-owned disposable local Control stack with synthetic signed identities and fixtures, verified denial of external egress, no production/provider credentials, and a counting in-process fake provider. Record exact source/tool identities, authorization and transaction assertions, concurrency and restart results, fake call counts and task-owned cleanup. Stop if those boundaries cannot be demonstrated or if installation, downloads, remote resources or expenditure would be required. No test, SQL, service startup, mailbox access or sending was performed by this source checkpoint.

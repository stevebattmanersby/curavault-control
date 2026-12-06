# Mailbox case and current session authority amendment

**Architecture review candidate · 6 December 2026**

This amendment resolves the two missing authority inputs in [Control #22](https://github.com/stevebattmanersby/curavault-control/issues/22#issuecomment-7448884229). The existing adapter contract remains in [the approved design](AUTHORITATIVE_ADAPTER_DESIGN.md). The [producer checkpoint](AUTHORITATIVE_ADAPTER_PREREQUISITES_20261206.md) records the source search and scope boundary. The published Control main and the approved scope have the same application and Supabase trees. Neither identifies a canonical mailbox case ACL or a verifier for the exact current Auth session. Supabase supplies the underlying Auth session identity and sign-out state.

This one-file review candidate changes no runtime behavior. The proposed database roles, grants and authorization logic are HIGH risk under the Control constitution. Review this exact architecture before approving that implementation delta. Use the existing disposable adapter milestone for the combined proof where its scope applies.

## Choose one canonical case source

Use a private Control Postgres mailbox case row and one current assigned Owner for the initial controlled reply path. This is the smallest source supported by the evidence. Replace that choice only if a reviewed existing case source is identified with exact schema/API, permissions and revocation semantics. Keep the two implementations mutually exclusive.

- The case row holds a server-generated opaque ID, canonical mailbox reference, classification, current Owner assignment and monotonically increasing revision. The mailbox/turn mapping binds the inbound turn to the exact case. Keep one logical reply slot per canonical mailbox and inbound turn across aliases, assignments and revisions.
- Creation and assignment are controlled transitions. Resolve mailbox and inbound identifiers through authoritative server-side mapping. A browser case selector is only a locator. The initial local proof uses a trusted synthetic enrollment path with no Gmail intake. Enroll a real case only under a separately approved operational process. A role alias, mailbox label or operational support session supplies no case grant.
- Current access requires the assigned subject and an active Owner row from the existing allow-list. Apply the same case-access predicate to protected projections and exports. Reassignment, closure, classification change or revocation invalidates stale approvals by bumping the case revision atomically. Keep the affected data in the existing private support boundary, with no case bodies, addresses, patient references or credentials in the case record or general audit output. Leave the existing operational support sessions unchanged.

## Verify the exact current Auth session

Keep the existing Supabase Auth and AAL2 path. The trusted request boundary verifies the project issuer, intended audience, signature, expiration and AAL2. Derive subject and session ID exclusively from verified claims. The transition resolves that exact session and matching user in authoritative Auth state. Validate the applicable expiry, inactivity and MFA semantics against the pinned Auth implementation and effective settings. An unexpired token can outlive sign-out. A remaining session row can outlive a policy deadline. A missing, ambiguous or unavailable decision denies the transition. [Supabase session validity](https://supabase.com/docs/guides/auth/sessions#how-to-ensure-an-access-token-jwt-cannot-be-used-after-a-user-signs-out)

Keep the check inside the controlled reserve and claim transaction. Prefer an internal invoker path with minimal grants. If the Auth row lock requires narrowly privileged access, use a sealed private helper that exposes only allow/deny to the dedicated transition principal. Derive identity from the trusted request, use fixed schema-qualified references, and explicitly revoke general execute. The browser, worker and ordinary API roles receive no session-table privileges and no standalone lookup endpoint. Grant only the columns and privileges proven necessary for the pinned schema and row lock. Review effective privileges and the helper owner before the candidate can pass. A broad client or worker service role is outside the amendment.

## Bind both decisions to the transition

| Transition | Required atomic result |
| --- | --- |
| Reserve | Require active AAL2 Owner, current bound Auth session and current assignment of the exact case and mailbox/turn. Store subject, session ID, case revision, frozen digest and bounded server expiry on the existing logical reply slot. Append the protected event in the same commit. |
| Claim | Receive the same Owner and session through a fresh verified request. Recheck active role, current session, case/turn, revision, classification, connection generation, alias, digest and expiry. Commit the unique attempt and protected event before returning a dispatch permit. Apply the approved pause and dispatch fence. |
| Deny or recover | Authority read failure or ambiguous claim commit produces zero submissions. After claim, a lost outcome remains held for manual reconciliation. A new session may supersede only an unclaimed approval and must produce an audit event. |

Use a consistent lock order over the session, active Owner, case and slot rows, with database-time expiry checks near the state write and bounded lock waits. Prove that the chosen locks actually conflict with Auth logout or revocation and with Control reassignment or demotion in the pinned implementation. A competing revocation that commits first denies claim. When claim commits first, that commit is the authorization point and a later revocation cannot recall provider I/O. Use bounded failure and rollback on contention or unverifiable ordering. Perform external I/O only after commit. If Auth and Control cannot participate in this ordering with scoped privileges, keep automated submission disabled and return that concrete compatibility finding for review. [PostgreSQL 17 row locking and privileges](https://www.postgresql.org/docs/17/sql-select.html#SQL-FOR-UPDATE-SHARE)

## Focused acceptance

| Witness | Required evidence |
| --- | --- |
| Authority provenance | Record exact Control/Auth source and version, effective session settings and the scoped role/privilege inventory. Prove signature verification, exact subject/session binding, assignment provenance and browser/worker grant denial. Use existing Auth and actual transition roles, with synthetic principals only. |
| Positive control | Same assigned, active AAL2 Owner reserves and claims the exact case/turn with the same current session. One attempt, one fake provider call and one protected event per committed transition. |
| Refusals | Exercise another case/mailbox, unassigned Owner, demotion, AAL1, AAL2 Support, switched subject/session, still-unexpired token after actual sign-out, applicable session deadlines, unverifiable session, changed assignment and reclassification. Each claim refusal must leave the slot unsent, with zero provider calls. No persisted bearer, correspondence or broad audit projection. |
| Ordering and failure | Use independent transactions for logout/revocation versus claim, and reassignment versus claim. Capture both commit orders. Inject protected event failure and unknown acknowledgement. Assert rollback when appropriate, zero submission on unknown claim commit and no automatic retry of a held outcome. Reuse unchanged disconnected restart evidence. |

Request exact-head architecture disposition from CV-03 after consumer runtime work. The existing Control owner can then build the bounded delta in isolation after the authority change is approved. Run one denied-egress disposable proof under the existing reviewed milestone scope, with a counting fake provider only at the delivery boundary. Keep current manual branded correspondence and the existing Support Watch operating path. No mailbox grant, provider call, live sending or consumer release dependency follows from this amendment.

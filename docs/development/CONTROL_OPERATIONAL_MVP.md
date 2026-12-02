# Control operational MVP

Source baseline: `d5144c0d381930dcc53dfcd052670dd00b0bf341` on
`codex/control-operational-mvp`. The table records source contracts and
verification work for the operators. Production availability requires
separate evidence.

| Workflow | Existing source | Remaining operational gate |
| --- | --- | --- |
| Customer support | `support_queue_page.dart`, `support_session_detail_page.dart` and existing `getSupportSessions/getSupportSessionDetail` use `admin_support_sessions` and the detail RPC. The retained `performSupportAction` contract is gated in these pages. | Verify monitored inbound and reply-as delivery, ticket ownership, permitted source fields, exact server-side role checks and durable action audit. Record ticket references without including health data in inboxes or support notes. |
| Privacy requests | The existing repository exposes `getComplianceRequests` and `performComplianceAction`; the Compliance page gates the case data and actions. The summary RPC does not supply detail rows, consent or terms acceptance records, or authoritative retention counters. | Verify a usable public intake, identity verification, the actual app export and erasure lifecycle, completion evidence and incident handling. Historical or missing counters are insufficient evidence of an empty queue. |
| Billing support | `billing_page.dart` uses `getBillingSummary` and the existing billing contract. | Verify any claim about effective access against the authoritative app entitlement and provider lifecycle. An operator needs a safe escalation route for refunds, discrepancies and restoration. |
| Audit | `audit_logs_page.dart` and `getAuditLogs` read the existing bounded `admin_audit_log` result for Owner and Compliance. `getAuditSummaryRow` is separate. | Verify RLS, AAL2, append-only coverage, summary semantics and exact-head denial cases. The live read does not apply the date range. Add and verify an authoritative time filter before exposing it as a live control. |
| Security escalation | `security_checklist_page.dart` provides manual escalation guidance. | Operations must identify the designated incident owner, a verified internal channel and a backup contact. Exercise triage, acknowledgement and handoff with synthetic evidence before launch. |

Use the UTC timestamp, system, audit event or ticket reference, and a short
operational description when escalating. Keep credentials, raw logs and health
data out of tickets and ordinary email. Request incident containment or customer
notifications through the approved incident process.

## Shared contract requests for #99

These are interface requirements for separate architecture and owner review.
The Control branch introduces no shared RPCs, migrations, grants or data writes.

| Capability | Minimum contract and evidence before enabling it |
| --- | --- |
| Queue retrieval | A role-scoped read with exact opaque ticket reference and supported status predicates, a bounded limit, and a stable cursor using creation time plus ID. Return window coverage and supported filters. Demonstrate older-case retrieval and denial of unrelated restricted cases under AAL2. |
| Case transitions and manual inbox | Allow-listed action, case ID, expected revision, idempotency key and reason/category codes for assignment, next action, escalation, closure and reopen. A trusted boundary makes the update and append-only audit atomic. The caller supplies only an opaque inbox reference, never message or attachment content. Prove concurrent reassignment, retry and audit-failure behavior before exposing writes. |
| Account and entitlement summary | Existing lookup authority and audit must be confirmed. A scoped resolver should return the effective plan/status/provider/limits, observation and authoritative source timestamps with documented freshness, and nullable trial dates. Preserve the difference between absent, unknown and verified zero. Client request time cannot establish billing freshness. |
| Restricted privacy tracking | List and fetch request IDs, types, scoped account references, assigned owner, identity-verification state, deadlines and resolution references for approved Compliance/Owner identities. Mutations need expected revision, idempotency and authoritative audit. Verify policy-defined deadlines and keep fulfillment with existing approved export/erasure services; no medical payload, attachment or identity-document storage. |
| Operational audit | Return authoritative metadata-only events with stable IDs, UTC times, actor, action, outcome and opaque related reference. Derive actor from the authorized session. Verify retention, export redaction and bounded retrieval; require the supported server time predicates before enabling date filtering in Control. |

The interim manual inbox/incident instructions require verified routing, named
staff, approved secure handoffs and a source of record. The Control screen does
not create tickets, verify requester identity, send mail or acknowledge incidents.
Treat the current UI fields as scoped observations until those dependencies pass.

Release evidence should include the exact tested head, owner and denied-role
sessions, synthetic support and rights requests, source coverage and audit trail,
and explicit disposition of unavailable capabilities. If a presentation
regression is found, revert the affected UI change; backend permissions,
records and routes require their own approved recovery procedures.

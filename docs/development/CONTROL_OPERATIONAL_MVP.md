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

## Audit CSV handling for operators

During synthetic acceptance, use the authorized Owner or Compliance account and
an approved local workspace. Record the Control candidate SHA, applied filters,
export time and observed row count in the restricted evidence register. Confirm
that the screen marks unavailable data and disables export after a failed
refresh or filter mismatch. Keep original downloads in approved restricted
storage under the retention schedule. Share the event reference and outcome in
the handoff, with the export itself retained in restricted storage.

For exact checks on Windows, read the original export with a UTF-8 CSV parser.
This example reads the selected file as text fields and reports only the count.

```powershell
$rows = @(Import-Csv -Encoding utf8 -LiteralPath 'C:\path\to\audit-export.csv')
$rows.Count
```

Compare scoped audit fields against the original export or this parsed result.
Treat the leading apostrophe on a protected cell as part of the export's safety
encoding. An audit export represents the bounded rows shown by the app. A row
count alone cannot establish complete audit coverage.

Independent Windows Excel 16 checks showed that the seven synthetic protected
cells stayed literal. Opening the CSV directly preserved the quoted multiline
cell but misread UTF-8 characters and dropped leading zeros from identifiers.
The legacy explicit UTF-8 import with every column set to text preserved the
characters and identifiers but split a quoted multiline field into two rows.
The UTF-8 parser above preserved the eight synthetic rows, the original
identifiers and multiline contents. Use spreadsheet copies for exploratory
review only after checking row count and key fields against the original. Keep
resaved files separate from the audit evidence. Other spreadsheet applications
and save/reimport behavior need their own verification before operational use.

If a field or row differs after import, close the derived copy and return to the
original export. Escalate a repeated mismatch with the candidate SHA, import
method and synthetic reproduction through the restricted audit or incident
channel. Confirm named operators, the storage location, retention and secure
escalation during release acceptance.

## Synthetic operator acceptance

Run this checklist only after the integration lead confirms a healthy isolated
Control target and provides the exact candidate SHA, backend identity, test
account roster and expected records. Use a fresh browser profile and synthetic
references. Confirm the application origin and Auth target before signing in.
Keep session material and authenticator setup data out of evidence.

| Scenario | Expected outcome |
| --- | --- |
| Allow-listed role signs in before MFA | Show the MFA step. Protected views stay unavailable until successful verification. An invalid code leaves the viewer unauthorized. After sign-out, protected content stays unavailable. |
| Owner, Support, Compliance, Admin, Billing and Read-only at AAL2 | Owner can reach support, compliance, audit and security. Support can reach support and account lookup. Compliance can reach compliance, audit and security. Admin can reach security. Billing and Read-only have no access to those three restricted operational areas or support. Check both navigation and direct route entry using each synthetic role. |
| Support incident handoff | Find an opaque reference inside the fetched queue window. Search outside the window and confirm the screen describes that limit. Rehearse a restricted incident handoff with only timestamp, system and opaque reference. Control should neither create a case nor send a notification. |
| Privacy request handoff | As Compliance, record a synthetic reference, date received, assigned owner, verification status and configured deadline in the approved rehearsal record. Route unresolved verification to the privacy lead. Verify no account disclosure or account state change occurs in Control. |
| Audit and export | As Owner or Compliance, verify loaded row scope, actor and outcome against seeded events. Export the loaded rows, read as UTF-8 text, and compare the expected rows. Failed refresh and unmatched filter suppress export. Other roles cannot export. |
| Entitlement visibility | Compare a known observation and an unavailable observation. Missing authority or timestamps must remain unknown. No plan, billing state or entitlement changes are made. |

Record only the exact head, scenario, role, expected and observed outcome, and
redacted evidence reference. Treat any unexpected protected view or action as a
stop condition. UI role tests and an offline acceptance run do not establish
server authorization or audit atomicity. Run authenticated acceptance only when
the reviewed server contracts and isolated runtime are supplied.

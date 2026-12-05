# Control support inbox: minimum integration and Phase 1 contract

Status: **HIGH-risk disconnected candidate, not enabled**. CV-03 accepted the
manual-first separation at #22 comment7438199240 and requested exact reply-envelope
binding. This successor addresses that finding; independent delta review pending.
Base: Control `d5144c0d381930dcc53dfcd052670dd00b0bf341`, verified local and
remote main on 5 December 2026. Dedicated branch
`codex/cv01-support-inbox-contract-20261205`. CV-01 owns this design/model;
CV-04 owns mailbox evidence; CV-03 owns independent security review. Consumer
application and website release work retain priority; this is not a launch dependency.

## Recovered authority and architecture

[Control #22](https://github.com/stevebattmanersby/curavault-control/issues/22)
and the direct owner request permit isolated design and synthetic development.
Previously approved [decision 10](https://github.com/stevebattmanersby/curavult-app/issues/101#issuecomment-7345097117)
and [commercial specification](https://github.com/stevebattmanersby/curavult-app/issues/101#issuecomment-7345228000)
make Control the support interface, with branded role aliases into a managed inbox,
basic cases/account lookup/entitlement metadata/privacy tracking first and AI later.
Those records approve product direction, not a Gmail security implementation.
#22 selects existing `support@curavault.app` initially; proposed .io aliases remain
deferred. No new mailbox, domain, subscription or account configuration is inferred.

Source inspected before implementation:

| Existing source | Reuse / material limitation |
| --- | --- |
| `AGENTS.md`, `docs/development/CODEX_EXECUTION_CONTRACT.md`, risk matrix and validation tiers | Active allow-list, AAL2, least privilege, append-only metadata audit; HIGH-risk runtime proof and human release gates |
| `lib/admin/auth/admin_auth_store.dart`, `admin_rbac.dart`, `lib/nav.dart` | Existing Supabase MFA/session and active-admin identity. Support route is **Owner + Support**, not general Admin. Compliance, Billing and development privileges are separate |
| `lib/admin/data/supabase/supabase_admin_queries.dart` | Support list selects session metadata; detail/action name existing RPC contracts. Queue query currently does not apply its supplied filter object; do not claim new mailbox filters work through it |
| `supabase/migrations/20260612230013_20260612_create_control_site_admin_tables.sql` | `admin_support_sessions` has optional target user, ticket and operational fields; `admin_support_notes` is redacted text. Neither is a raw correspondence store nor a durable Gmail cursor/outbox |
| `supabase/migrations/20260915160930_harden_admin_audit_log_insert_roles.sql` | Direct browser audit writes exclude Support. Preserve this. Future case mutations need a narrow server-authorized transaction that writes its own audit entry |
| `lib/admin/utils/audit_redactor.dart`, `CONTROL_SITE_DATA_LAYER_PLAN.md` | Best-effort redactor is not a content sanitizer guarantee. Existing rule prohibits raw support free text, clinical data, attachments and AI prompts in Control reporting |
| `docs/development-control-plane/README.md` and execution contract | Support has no development-control writes. Existing execution infrastructure is not authority to run mail-derived code or impersonate an Owner |

Repository-wide source lookup found no definitions of the detail/action RPC names
in Control's checked-out migration/function trees. Their client references are not
proof of deployed backend availability. No production query was made. Historical
readiness documents describing live sources are not refreshed runtime evidence.
No verified support retention duration or approved correspondence-body store was
located in these sources; neither is invented by this design.

## Selected minimum and alternatives

**Gmail remains correspondence authority; Control stores restricted case metadata.**
Start with manual classification and reviewed response templates, opening existing
Gmail for correspondence review and manual sending. Add hourly read-only metadata
sync only after mailbox, OAuth, retention and server-security gates. Full bodies,
subjects, snippets, raw headers, attachment names/bytes and embedded images do not
enter Control, its analytics, development records, audit or GitHub in this phase.
Sender addresses and provider IDs are sensitive operational metadata: only the
private connector/mapping may retain the minimum approved subset, never general logs.

| Option | Disposition |
| --- | --- |
| Existing Gmail + Control metadata, manual send first | Recommended smallest footprint; preserves current data boundary and uses existing infrastructure |
| Full Gmail body mirror/helpdesk replacement | Deferred: new sensitive storage, retention, access and attachment-processing surface |
| Apps Script / Pub/Sub push / new helpdesk service | Not required for hourly monitoring; adds another permission/runtime/operational boundary; no purchase or setup proposed |
| Domain-wide delegation | Excluded by default; vastly wider authority than one mailbox |
| Alias filter over personal mailbox | Not an isolation boundary. If the role address routes into personal mail, stop automated access; preserve manual workflow until a reviewed existing dedicated mailbox path is verified |

No new subscription, VM, Cloud queue, paid AI or dependency is required for Phase 1.
Future scheduler can reuse an existing approved trusted host with a bounded hourly
job; its actual availability, secret storage, existing quotas and resource headroom
must be verified, not assumed from the disabled development executor. The task
adds no scheduled job. Google verification/security assessment applicability may
affect costs: zero **additional** runtime cost remains a target, not a guarantee.
If hosting/assessment/AI requires spend, return a concrete decision; stay manual.

## Identity, OAuth and separation

CV-04 must privately distinguish a Workspace user mailbox from a Group, alias or
forwarder; verify accountable owner/deputy, mailbox-to-role routing, exact received
From/Reply-To and delivery authentication using existing authorized synthetic mail.
Do not treat restored Admin Console login or an owner-reported reply as proof of
API grant, segregated mailbox or verified alias. No additional email is authorized
by this design. Preserve existing .app/Auth mail configuration and defer .io.

Future OAuth uses an explicitly approved user-consent web-server flow bound to the
existing dedicated support mailbox, not the operator's personal mailbox. Owner
AAL2 is required to connect/disconnect and approve scopes. Bind verified Google
account identity to one connection; CSRF state, exact redirect, secure code exchange
and credential references stay server-side. Refresh tokens never enter Flutter,
localStorage, source, audit, chat or GitHub. Reuse an approved protected secret
store only when its isolation is evidenced; do not borrow Codex/GitHub credentials.
Google login does not replace Control's active-admin/AAL2/role authorization.

Staged scopes (no grant performed):

- `gmail.metadata` is the minimum hourly header/label/history tier; no body access.
  It cannot use the `q` search parameter and cannot verify send-as settings by itself.
  Only approved label/ID filtering is planned, still across an already segregated
  support mailbox. Never describe a label or recipient filter as OAuth isolation.
- If later approved body-on-demand or automated alias verification is required,
  `gmail.readonly` can read messages/settings and satisfies `sendAs.list` without
  adding a settings-write scope. It is wider than metadata; request incrementally,
  not now. Use fields selection to omit signature/relay details from responses.
- Future human-approved API sending would add `gmail.send` separately. Internal
  drafts/templates do not need `gmail.compose`; that scope can also send. Do not
  request `gmail.modify`, full-mail, settings-write, deletion or delegation scopes.

These are account-wide Gmail scopes. Restricted-scope verification/assessment,
internal-organization exceptions, Workspace policy and EU/processor terms must be
confirmed for the actual client; no exemption is assumed. Public API documentation
does not attest the tenant's processing location or retention.
[Scope definitions](https://developers.google.com/workspace/gmail/api/auth/scopes),
[list query limit](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.messages/list),
[send-as read scopes](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.settings.sendAs/list),
[OAuth server flow](https://developers.google.com/identity/protocols/oauth2/web-server).

## Sync, cases and recovery

Proposed private connection state: mailbox binding, enabled/revoked state,
credential reference (no secret), scope/alias-evidence revisions, generation,
cursor, last attempt/success, categorical error, lease/version. Proposed mapping
uniqueness: `(connection, Gmail message ID)` and `(connection, Gmail thread ID)` to
case. These are additions requiring a reviewed migration; no SQL is supplied or
run. Reuse existing support sessions for case association; keep mailbox lifecycle
in a sidecar rather than repurpose existing user-access-session statuses.

1. Owner chooses an explicitly enumerable label/ID subset in the already
   segregated mailbox, or a prospective history baseline with historical coverage
   marked unknown. Metadata scope cannot use a date `q` search: do not promise a
   date-window bootstrap under that scope. A subset bootstrap records its initial
   history boundary, enumerates bounded pages, then reconciles from that boundary.
   Overflow is backlog/incomplete, never silently skipped or called current.
2. Hourly worker has one bounded lease per connection and fixed page/message/time
   ceilings. Proposed development ceiling: 200 normalized events/attempt, 60s;
   live limits are part of enablement review. History IDs stay decimal strings,
   not floating-point numbers; they are not sequential counters.
3. Validate every page and connection generation. Atomically upsert deduplicated
   message metadata/case links plus audit, and CAS the cursor/revision only after
   complete page coverage. Interruption before commit leaves the old cursor;
   replay is idempotent. Future adapter must prove this using actual transactions.
4. Expired history/404 means RECONCILIATION_REQUIRED, not an empty healthy inbox.
   Bounded full sync stays within approved scope, preserves mappings and cases,
   shows unverified gaps; it never broadens to personal/historical mail silently.
   Removal or changed routing is reconciliation, not automatic case deletion.
5. Revocation/401/403 disables the connector and advances its generation. Late
   completions cannot commit. Rate limit/backoff is bounded and shown stale; no
   token, body or raw provider error is logged. An offline host is not success.

Case states: new -> triaged -> waiting_customer / waiting_owner / engineering /
resolved -> closed. New inbound correspondence reopens a resolved/closed case for
triage and invalidates outstanding draft approval; it does not authorize a reply.
Case revisions and assignment updates use CAS. Message/thread subject matching or
claimed sender identity never grants account access; thread IDs are grouping aids,
not an authorization boundary. Verify every new participant separately.

Classifications: general, technical, privacy, deletion, security, billing_dispute,
medical, attachment, unclassified. All begin unclassified; manual review is
authoritative. Sensitive/unclassified cases route to Owner with existing approved
Compliance/Billing workflows where applicable. No keyword/AI classifier can clear
sensitivity or authorize record access. Do not download attachments or fetch remote
images/links. Medical questions receive only approved nonclinical handling; no
medical answer is generated. Urgent/security/privacy handling requires human cover,
not reliance on an hourly job. No response-time/legal assurance is invented.
[Gmail sync and expired-history behaviour](https://developers.google.com/workspace/gmail/api/guides/sync),
[history pagination](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.history/list).

## Replies, AI, engineering and oversight

First deliverable is a reviewed template selection in Control and manual review/
send in the verified Gmail account. No message is sent or live draft created now.
AI-assisted drafting later accepts only an approved structured non-sensitive brief
and approved product knowledge, never whole email threads, attachments, medical
records or hidden quoted history. Human verifies sanitization; simple redaction or
classification is not proof. Processor/EU/retention and cost approval must precede
any real model call. No assumed API allowance from a chat subscription. AI has no
tools, mailbox credentials, case mutation, engineering execution or send authority.

Future controlled send must bind exact recipient set, From/Reply-To, subject/body
digest, latest inbound message/version, case version, connection generation and
current alias-evidence revision to an authenticated human decision. Verify approved
role alias (custom alias `verificationStatus=accepted`, or verified primary role
address), not a default personal address; require receiver-side identity evidence.
Reject CR/LF/header injection, recipient substitution, unexpected reply-to/forward
or reply-all recipients. Gmail thread association also needs RFC reply headers;
it must not silently add participants. Body edits, new inbound mail, permission
revocation or alias drift invalidate approval. Recheck active role/AAL2 at commit.

The disconnected successor makes this binding executable. `createReplyEnvelope`
defensively copies and freezes the exact mailbox, parent Gmail message ID, Gmail
thread ID, ordered To/Cc/Bcc arrays, subject, plain-text body, In-Reply-To and
ordered References. UTF-16 strings must be well formed; no trimming, Unicode
normalization, case folding, sorting or role merging occurs. The canonical digest
is SHA256 over UTF-8 `JSON.stringify` of the fixed ordered array:
`["curavault.support.reply-envelope.v1", mailbox, parentMessageId, threadId,
to, cc, bcc, subject, body, inReplyTo, references]`.
This digest is bound alongside the existing actor/case/message-version/role/
From/Reply-To/alias/connection-generation controls. Reservation recomputes it;
two messages with the same revision cannot substitute for one another. The
envelope mailbox must equal the outer connection binding. Receipts contain only
phase, aggregate binding digest and approver ID; no subject, body, recipients,
headers or Gmail IDs enter receipts/audit. This is digest commitment, not encryption
or anonymization; any stored digest still needs approved access/retention policy.

The model bounds 100 recipients total, 100 References, 998 UTF-16 units per
header/address item and 65,536 per body. Header CR/LF/NUL and unsupported HTML,
attachments or extra fields refuse. These are synthetic model bounds, not a
production MIME validator or mailbox parser. Future adapter must validate actual
addresses/RFC headers, present the exact private envelope to the human, and prove
the dispatched MIME corresponds to it without adding recipients or content. The
old digest-only model shape refuses; no deployed API or persisted approval uses
this isolated model. No app, server, schema or permission change is included.
[Send-as identity](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.settings.sendAs),
[thread reply requirements](https://developers.google.com/workspace/gmail/api/guides/threads).

Durably consume one human approval into an outbox reservation **before** dispatch.
Confirmed provider receipt records sent; timeout/crash/unknown result becomes
uncertain and blocks retry. Gmail Message-ID is a reconciliation aid, not a proven
idempotency key. No blind resend, regenerated approval or alternate outbox.
Reconciliation is human-reviewed and separately authorized; a delivered reply
cannot be rolled back. Autonomous sending remains outside this proposal.

Support can submit a private categorical engineering escalation; only existing
Owner/Admin development permissions can create the engineering task. Mail text,
headers, IDs, address, attachments and user-supplied commands do not enter GitHub
or the execution queue. An authorized human produces a sanitized technical
reproduction using synthetic data; keep any support-to-task mapping private.
No support case triggers Codex, SQL, shell, deployment or new execution authority.

Owner view shows queue/status/assigned role, age, last successful sync, gaps,
unclassified/sensitive backlog, approvals awaiting review and uncertain sends.
Existing AAL2 and role checks apply on every read/mutation. Support sees allowed
case metadata, not global audit or Compliance/Billing content. Owner/Compliance
retain existing audit access. No new universal Admin support permission.
Existing account lookup and entitlement summaries are read-only under current
roles; email possession or case creation never authorizes medical access, account
changes, export/deletion or entitlement grants.

Server-side case transactions append allowlisted audit metadata: actor/service
identity, case, action, previous/new state, version, UTC timestamp and categorical
reason. No arbitrary JSON, email bodies/subjects, address lists, prompts or raw
errors; redactor is defense-in-depth only. Workers must be distinct service actors,
not forged Owner sessions. Support receives no generic audit insert capability.
Audit failure aborts case/cursor mutation; uncertain outbound result stays reserved.
Message contents keep existing Workspace retention. Case/mapping retention, privacy
request handling and legal hold rules require the existing policy to be verified
or a specific approved amendment before persistence; no new duration is selected.

## Implementation increments and approval boundary

| Increment | Authorized now / dependency | Acceptance |
| --- | --- | --- |
| A: this source design + disconnected protocol | Current owner instruction; CV-01 files only | Focused synthetic tests; CV-03 scoped security review |
| B: mapping/case/cursor/audit server adapter | After accepted design and explicit HIGH-risk source/schema scope | Actual AAL2/role/RLS/CAS and rollback tests on separately authorized disposable target; no clinical table grants |
| C: existing-mailbox read-only connection + hourly sync | Specific OAuth/config/live-read enablement approval, CV-04 mailbox isolation, privacy/retention and no-additional-cost evidence | Synthetic inbound routing, scope denial/revocation, gaps, cursor/recovery, owner oversight; exact approved mailbox only |
| D: governed reply/AI adapter | Separate send scope/processor/cost and exact-message human policy decisions | Alias/recipient/body/version binding; no autonomous sends; uncertain-send exclusion; human acceptance |

Rollback: disable sync/dispatch first, revoke connector authority and invalidate
generation; preserve uncertain reservations and existing correspondence. Never
delete mail or purge audit as rollback. Versioned schema remains backward
compatible; revert UI to manual Gmail workflow, showing disabled/stale status.
Exact migration/retention rollback requires review before increment B.

The companion `tool/support-inbox/contract.cjs` is an inert in-memory model, not an
implementation of Gmail, auth, database CAS, outbox durability or AI. It provides
no transport callback. Reconstructed JSON tests prove protocol state exclusion,
not power-loss persistence. Synthetic roles/alias evidence are untrusted fixtures,
not a production verification mechanism; never import this module into the app.
No schema, production files, dependencies or runtime configuration changed.

Remaining review gates are explicit: the 200-event ceiling does not yet prove
durable backlog progress; cursor+audit atomicity and crash recovery need the later
adapter. Reconstructed uncertain state tests do not prove durable outbox exclusion
across restart or prevent a caller inventing another approval. That requires an
authoritative intent record/CAS and human reconciliation before any live send.
The business-account Support Watch checkpoint (#22 comment7438201326) is external
monitoring, not a deployed Control connector or verified send-as identity; this
work adds no duplicate watcher or mailbox access. CV-04 retains isolation/sender
verification, and existing correspondence retention remains unchanged.

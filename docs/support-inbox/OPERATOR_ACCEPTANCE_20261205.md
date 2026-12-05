# Support mailbox operator acceptance

The approved disconnected base is `a98724e98f11f34631194ffb6e2154e29a029014`.
[Independent reply-binding review](https://github.com/stevebattmanersby/curavault-control/issues/22#issuecomment-7438996149)

The existing synthetic round trip verifies the received From and Reply-To as
`support@curavault.app` and the display identity as CURA VAULT LIMITED. SPF and
DMARC passed and DKIM was neutral. The alias uses the existing business inbox.
There is no evidence of a dedicated support mailbox or a provider-enforced
mailbox boundary. An alias and a Gmail filter do not restrict account-wide OAuth
scopes. The existing external Support Watch is separate from Control.

## Current operator workflow

Use the existing business Gmail workflow for correspondence. The founder handles
privacy, deletion and security requests directly, uses an agreed secure identity
check when needed, and keeps case notes and audit evidence categorical. Avoid
customer correspondence, credentials, medical material and raw identifiers in
the public repository. Existing role and reply identity are verified. No live
Control mailbox grants or sending follow from that verification.

## Disconnected operator witness

Run `node --test operator-workflow.test.cjs` from `tool/support-inbox`. The
fixtures compose the already reviewed intake, case, and reply-binding contract.
They cover metadata-only evidence, escalation after a case is reclassified as
private, and rejection of an old approval after an uncertain outcome. The
revision check and JSON reconstruction are fixture behavior. They demonstrate
the expected result, with actual transactional storage, failure/restart,
concurrency and recipient delivery still to be verified separately.

## Enablement evidence still needed

| Boundary | Required evidence before activation |
| --- | --- |
| Mailbox isolation | Identify an existing provider-enforced segregated mailbox path, or record the manual Gmail operating decision. Keep Control disconnected while only an alias has been verified. |
| Read-only intake | Approve the exact account, minimum staged scopes and trusted host. Verify account/scope denial, cursor gap handling, disconnection/revocation, append-only audit and retention using synthetic fixtures. A role address alone never establishes isolation. |
| Replies | Verify trusted AAL2 and actor/role identification, atomic single-use approval and one reservation per intent, stable thread/recipient/envelope binding, safe MIME handling, and an operator reconciliation path that holds uncertain outcomes. Keep human-reviewed drafts in the approved manual workflow until a separate live send decision. |
| Privacy workflows | Verify restricted ownership, proportional identity checks, exclusions for raw mail and medical data, authorised retention and auditable actions. Provider-held correspondence stays in Gmail. |

This is MEDIUM-risk local validation tooling only. The later server, audit,
mailbox and sending work remains HIGH and needs its existing separate scope and
review. No provider, database, schema, app, CI or production configuration change.

# Disconnected support inbox protocol witnesses

Design: `docs/support-inbox/GMAIL_INTEGRATION_DESIGN_20261205.md`.
No Gmail/Supabase/AI SDK, network transport, secrets, database, app imports or
package install. Uses installed Node 22.17.1 and built-in crypto/test/assert only.
Run from this directory:

```powershell
node --permission --allow-fs-read=C:/Users/User/Documents/GitHub/curavault-control-support-inbox/tool/support-inbox --experimental-test-isolation=none --test contract.test.cjs
```

The allowlisted path is this dedicated worktree's test folder; adjust it to the
reviewer's owned checkout. No filesystem writes/child-process permission is given.
Node's permission model is not claimed to be a network firewall; the modules
contain no network/credential/transport API. No real mailbox or account fixture.

5 December actual result: **10 tests passed, zero failed**, exit 0. First runner
attempt from repository root was denied by the filesystem sandbox during test
discovery before tests; moving cwd to this allowlisted folder resolved it without
broadening permissions. No application, SQL or protected runtime was executed.

Witnesses cover duplicate pages, decimal history precision, partial/malformed
batch rollback, stale revision, connection revocation, expired cursor refusal,
thread substitution/removal, AAL/role negatives, sensitive-case escalation,
metadata-only audit shape, exact reply binding and uncertain outcome no-retry.

Limitations: trusted actor/alias validation, database atomicity/durability,
concurrent store CAS, safe MIME/HTML handling, real sender identity, persistence
retention, attachment rejection at the gateway, scheduling, OAuth revocation and
actual provider receipt reconciliation are unimplemented and need separate proof.
The pure planner can be called twice with the same stale snapshot; the future
transaction adapter must compare revisions and consume approvals exactly once.
Do not claim these tests establish live mailbox or send readiness.

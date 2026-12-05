'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { planSyncCommit, transitionCase, approveReply, reserveReply, recordReplyOutcome } = require('./contract.cjs');
const owner = { id: 'owner1', active: true, aal: 'aal2', role: 'owner' };
const support = { ...owner, id: 'support1', role: 'support' };
const initial = () => ({ mailbox: 'synthetic-mailbox', epoch: 1, revision: 0, cursor: '90071992547409930', messages: [] });
const batch = () => ({ mailbox: 'synthetic-mailbox', epoch: 1, revision: 0, from: '90071992547409930', through: '90071992547409939', complete: true, events: [{ id: 'm1', thread: 't1', type: 'observed' }] });
const binding = () => ({ caseId: 'case1', caseRevision: 1, messageRevision: 1,
  mailbox: 'synthetic-mailbox', epoch: 1, category: 'general', from: 'support@curavault.app',
  replyTo: 'support@curavault.app', aliasRevision: 1, aliasAccepted: true,
  recipientDigest: 'a'.repeat(64), bodyDigest: 'b'.repeat(64) });
const refused = fn => assert.throws(fn, /^Error: support_contract_refused$/);

test('duplicate pages create one message; decimal history IDs are not JS numbers', () => {
  const b = batch(); b.events.push({ ...b.events[0] });
  const first = planSyncCommit(initial(), b);
  assert.equal(first.next.messages.length, 1);
  assert.equal(first.audit.changedMessages, 1);
  const replay = { ...b, from: first.next.cursor, revision: 1 };
  assert.equal(planSyncCommit(first.next, replay).audit.changedMessages, 0);
});
test('partial page or late malformed event never mutates cursor or prior state', () => {
  const state = initial(), original = JSON.stringify(state);
  refused(() => planSyncCommit(state, { ...batch(), complete: false }));
  const b = batch(); b.events.push({ id: 'm2', thread: 't2', type: 'observed', body: 'synthetic forbidden text' });
  refused(() => planSyncCommit(state, b));
  assert.equal(JSON.stringify(state), original);
});
test('concurrent stale batch, changed mailbox and revoked generation fail closed', () => {
  const b = batch(), next = planSyncCommit(initial(), b).next;
  refused(() => planSyncCommit(next, b));
  refused(() => planSyncCommit(initial(), { ...b, mailbox: 'other' }));
  refused(() => planSyncCommit({ ...initial(), epoch: 2 }, b));
});
test('cursor regression, fabricated equal-cursor changes and 404-shaped data are refused', () => {
  refused(() => planSyncCommit(initial(), { ...batch(), through: '90071992547409929' }));
  refused(() => planSyncCommit(initial(), { ...batch(), through: initial().cursor }));
  refused(() => planSyncCommit(initial(), { ...batch(), through: '0' + initial().cursor }));
  refused(() => planSyncCommit(initial(), { error: 404 }));
});
test('reconstructed metadata snapshot retains removals; thread substitution cannot create another case', () => {
  const first = planSyncCommit(initial(), batch()).next;
  const removal = { ...batch(), from: first.cursor, through: '90071992547409940', revision: 1,
    events: [{ id: 'm1', thread: 't1', type: 'removed' }] };
  const restored = JSON.parse(JSON.stringify(planSyncCommit(first, removal).next));
  assert.equal(restored.messages[0].removed, true);
  refused(() => planSyncCommit(restored, { ...removal, revision: 2, from: restored.cursor,
    through: '90071992547409941', events: [{ id: 'm1', thread: 't1', type: 'observed' }] }));
  refused(() => planSyncCommit(first, { ...removal, events: [{ id: 'm1', thread: 'other', type: 'observed' }] }));
});
test('existing owner/support AAL2 roles only; unknown, stale and broader admin role denied', () => {
  const item = { id: 'case1', revision: 0, status: 'new', category: 'general' };
  for (const role of ['admin', 'billing', 'compliance', 'read_only', 'unknown']) {
    refused(() => transitionCase(item, 'triaged', { ...owner, role }));
  }
  refused(() => transitionCase(item, 'triaged', { ...owner, aal: 'aal1' }));
  refused(() => transitionCase(item, 'triaged', { ...owner, active: false }));
  assert.equal(transitionCase(item, 'triaged', support).next.status, 'triaged');
});
test('all sensitive or unclassified cases require escalation; no direct close shortcut', () => {
  for (const category of ['unclassified', 'privacy', 'deletion', 'security', 'billing_dispute', 'medical', 'attachment']) {
    const item = { id: 'case1', revision: 0, status: 'new', category };
    refused(() => transitionCase(item, 'triaged', support));
    assert.equal(transitionCase(item, 'waiting_owner', support).next.status, 'waiting_owner');
    refused(() => approveReply({ ...binding(), category }, support));
  }
  refused(() => transitionCase({ id: 'case1', revision: 0, status: 'new', category: 'general' }, 'closed', owner));
});
test('case audit is allowlisted metadata without body, subject or mailbox identifier', () => {
  const result = transitionCase({ id: 'case1', revision: 0, status: 'new', category: 'general' }, 'triaged', support);
  assert.deepEqual(result.audit, { event: 'support_case_transition', actor: 'support1', from: 'new', to: 'triaged' });
  refused(() => transitionCase({ ...result.next, subject: 'synthetic free text' }, 'resolved', owner));
});
test('reply approval binds recipients/content, case/message versions, alias and connection epoch', () => {
  const b = binding(), approval = approveReply(b, support);
  for (const patch of [{ recipientDigest: 'c'.repeat(64) }, { bodyDigest: 'c'.repeat(64) },
    { caseRevision: 2 }, { messageRevision: 2 }, { aliasRevision: 2 }, { epoch: 2 },
    { aliasAccepted: false }, { from: 'other@example.invalid' }, { replyTo: 'other@example.invalid' }]) {
    refused(() => reserveReply(approval, { ...b, ...patch }, support));
  }
  refused(() => reserveReply(approval, b, owner));
  assert.equal(reserveReply(approval, b, support).phase, 'reserved');
});
test('reconstructed uncertain send cannot be retried or marked successful', () => {
  const b = binding(), reserved = reserveReply(approveReply(b, support), b, support);
  const uncertain = JSON.parse(JSON.stringify(recordReplyOutcome(reserved, 'uncertain')));
  refused(() => reserveReply(uncertain, b, support));
  refused(() => recordReplyOutcome(uncertain, 'confirmed'));
  refused(() => reserveReply(reserved, b, support));
  assert.equal(recordReplyOutcome(reserved, 'confirmed').phase, 'confirmed');
});

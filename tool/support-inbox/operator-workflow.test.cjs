'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const {
  approveReply,
  createReplyEnvelope,
  planSyncCommit,
  recordReplyOutcome,
  reserveReply,
  transitionCase,
} = require('./contract.cjs');

const owner = { id: 'synthetic-owner', active: true, aal: 'aal2', role: 'owner' };
const support = { ...owner, id: 'synthetic-support', role: 'support' };
const mailbox = 'synthetic-mailbox';
const route = 'support@curavault.app';

function stagedReply() {
  const inbox = { mailbox, epoch: 1, revision: 0, cursor: '100', messages: [] };
  const sync = planSyncCommit(inbox, {
    mailbox, epoch: 1, revision: 0, from: '100', through: '101', complete: true,
    events: [{ id: 'message-1', thread: 'thread-1', type: 'observed' }],
  });
  const triage = transitionCase({
    id: 'case-1', revision: 0, status: 'new', category: 'general',
  }, 'triaged', support);
  const [message] = sync.next.messages;
  const envelope = createReplyEnvelope({
    mailbox, parentMessageId: message.id, threadId: message.thread,
    to: ['operator-fixture@example.invalid'], cc: [], bcc: [],
    subject: 'Synthetic subject marker', body: 'Synthetic body marker',
    inReplyTo: '<fixture@example.invalid>', references: [],
  });
  return {
    sync,
    triage,
    binding: {
      caseId: triage.next.id, caseRevision: triage.next.revision,
      messageRevision: sync.next.revision, mailbox, epoch: sync.next.epoch,
      category: triage.next.category, from: route, replyTo: route,
      aliasRevision: 1, aliasAccepted: true, envelope,
    },
  };
}

test('synthetic intake and triage keep correspondence out of audit and receipts', () => {
  const { sync, triage, binding } = stagedReply();
  const receipt = recordReplyOutcome(
    reserveReply(approveReply(binding, owner), binding, owner), 'confirmed',
  );
  assert.deepEqual(sync.audit, { event: 'support_sync_committed', changedMessages: 1 });
  assert.deepEqual(triage.audit, {
    event: 'support_case_transition', actor: support.id, from: 'new', to: 'triaged',
  });
  assert.deepEqual(Object.keys(receipt).sort(), ['approvedBy', 'binding', 'phase']);
  const evidence = JSON.stringify([sync.audit, triage.audit, receipt]);
  assert.doesNotMatch(evidence, /Synthetic (?:subject|body)|example\.invalid|support@|thread-1|message-1/);
});

test('a later privacy classification blocks the earlier ordinary-support approval', () => {
  const { triage, binding } = stagedReply();
  const oldApproval = approveReply(binding, owner);
  const escalated = transitionCase({
    ...triage.next, category: 'privacy',
  }, 'waiting_owner', support);
  const latest = {
    ...binding, category: escalated.next.category, caseRevision: escalated.next.revision,
  };
  assert.equal(escalated.next.status, 'waiting_owner');
  assert.throws(() => approveReply(latest, support), /support_contract_refused/);
  assert.throws(() => reserveReply(oldApproval, latest, owner), /support_contract_refused/);
});

test('operator restart fixture refuses a stale approval while the intended reply is uncertain', () => {
  const { binding } = stagedReply();
  const priorApproval = approveReply(binding, owner);
  let state = { revision: 1, receipt: priorApproval };

  // Fixture-only CAS illustrates the future trusted adapter requirement.
  // JSON round-tripping models reconstruction, not crash-safe persistence.
  function reserveAt(revision, candidate) {
    assert.equal(state.revision, revision, 'stale outbox witness revision');
    state = {
      revision: revision + 1,
      receipt: reserveReply(state.receipt, candidate, owner),
    };
  }
  reserveAt(1, binding);
  state = JSON.parse(JSON.stringify({
    revision: 3, receipt: recordReplyOutcome(state.receipt, 'uncertain'),
  }));
  assert.throws(() => reserveAt(1, binding), /stale outbox witness revision/);
  assert.throws(() => reserveAt(3, binding), /support_contract_refused/);
  assert.throws(() => recordReplyOutcome(state.receipt, 'confirmed'), /support_contract_refused/);
  assert.equal(state.receipt.phase, 'uncertain');
});

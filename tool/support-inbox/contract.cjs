'use strict';

// Disconnected protocol model only. No transport, persistence, token, auth or UI
// adapter. Actor/evidence inputs are synthetic assertions, NOT trusted authority.
const { createHash } = require('node:crypto');
const fail = () => { throw new Error('support_contract_refused'); };
const id = value => typeof value === 'string' && /^[a-zA-Z0-9_-]{1,80}$/.test(value);
const digest = value => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);
const counter = value => Number.isSafeInteger(value) && value >= 0;
const history = value => typeof value === 'string' && /^(0|[1-9][0-9]{0,39})$/.test(value);
function exact(value, keys) {
  if (!value || typeof value !== 'object' || Array.isArray(value) ||
      Object.keys(value).sort().join(',') !== [...keys].sort().join(',')) fail();
}
function actor(value, ownerOnly = false) {
  exact(value, ['id', 'active', 'aal', 'role']);
  if (!id(value.id) || value.active !== true || value.aal !== 'aal2' ||
      !(ownerOnly ? ['owner'] : ['owner', 'support']).includes(value.role)) fail();
}
function hash(value) {
  return createHash('sha256').update(JSON.stringify(value)).digest('hex');
}

// A proposed whole-batch transaction: every page must be validated before this
// pure function returns a new cursor. A real adapter must atomically CAS revision,
// insert deduplicated metadata + audit, and commit the cursor in existing storage.
function planSyncCommit(current, batch) {
  exact(current, ['mailbox', 'epoch', 'revision', 'cursor', 'messages']);
  exact(batch, ['mailbox', 'epoch', 'revision', 'from', 'through', 'complete', 'events']);
  if (!id(current.mailbox) || !counter(current.epoch) || !counter(current.revision) ||
      !history(current.cursor) || !Array.isArray(current.messages) ||
      batch.mailbox !== current.mailbox || batch.epoch !== current.epoch ||
      batch.revision !== current.revision || batch.from !== current.cursor ||
      !history(batch.through) || BigInt(batch.through) < BigInt(current.cursor) ||
      batch.complete !== true || !Array.isArray(batch.events) || batch.events.length > 200) fail();
  const messages = new Map();
  for (const message of current.messages) {
    exact(message, ['id', 'thread', 'removed']);
    if (!id(message.id) || !id(message.thread) || typeof message.removed !== 'boolean' || messages.has(message.id)) fail();
    messages.set(message.id, { ...message });
  }
  let changes = 0;
  for (const event of batch.events) {
    exact(event, ['id', 'thread', 'type']);
    if (!id(event.id) || !id(event.thread) || !['observed', 'removed'].includes(event.type)) fail();
    const old = messages.get(event.id);
    if (old && old.thread !== event.thread) fail();
    // Removal is monotone in this initial model: a reappearance needs explicit
    // reconciliation, never an inferred restore or a new support case.
    if (old?.removed && event.type === 'observed') fail();
    const removed = event.type === 'removed';
    if (!old || old.removed !== removed) {
      messages.set(event.id, { id: event.id, thread: event.thread, removed });
      changes++;
    }
  }
  if (changes && batch.through === current.cursor) fail();
  if (!counter(current.revision + 1)) fail();
  return {
    next: { ...current, revision: current.revision + 1, cursor: batch.through, messages: [...messages.values()] },
    audit: { event: 'support_sync_committed', changedMessages: changes },
  };
}

const categories = ['unclassified', 'general', 'technical', 'privacy', 'deletion', 'security', 'billing_dispute', 'medical', 'attachment'];
const restricted = category => !['general', 'technical'].includes(category);
const statuses = ['new', 'triaged', 'waiting_owner', 'waiting_customer', 'engineering', 'resolved', 'closed'];
function transitionCase(value, next, context) {
  exact(value, ['id', 'revision', 'status', 'category']);
  if (!id(value.id) || !counter(value.revision) || !statuses.includes(value.status) || !categories.includes(value.category)) fail();
  actor(context);
  const edges = {
    new: ['triaged', 'waiting_owner'], triaged: ['waiting_owner', 'waiting_customer', 'engineering', 'resolved'],
    waiting_owner: ['triaged', 'resolved'], waiting_customer: ['triaged', 'resolved'],
    engineering: ['triaged', 'resolved'], resolved: ['triaged', 'closed'], closed: ['triaged'],
  };
  if (!edges[value.status].includes(next) || !counter(value.revision + 1)) fail();
  if (restricted(value.category) && context.role !== 'owner' && next !== 'waiting_owner') fail();
  return { next: { ...value, status: next, revision: value.revision + 1 },
    audit: { event: 'support_case_transition', actor: context.id, from: value.status, to: next } };
}

// Inert, plain-text envelope model, not an RFC/MIME parser or mail adapter.
// Preserve exact strings and array order: no trimming, case folding, Unicode
// normalization, recipient sorting or role merging after human approval.
function createReplyEnvelope(value) {
  exact(value, ['mailbox', 'parentMessageId', 'threadId', 'to', 'cc', 'bcc',
    'subject', 'body', 'inReplyTo', 'references']);
  const text = (v, max, empty = false) => typeof v === 'string' &&
    v.isWellFormed() && v.length <= max && (empty || v.length > 0);
  const header = (v, max, empty = false) => text(v, max, empty) && !/[\r\n\0]/.test(v);
  const list = (v, max) => Array.isArray(v) && v.length <= max &&
    Array.from(v).every(item => header(item, 998));
  if (!id(value.mailbox) || !id(value.parentMessageId) || !id(value.threadId) ||
      !list(value.to, 100) || !value.to.length || !list(value.cc, 100) ||
      !list(value.bcc, 100) || value.to.length + value.cc.length + value.bcc.length > 100 ||
      !header(value.subject, 998, true) || !text(value.body, 65536, true) ||
      !header(value.inReplyTo, 998) || !list(value.references, 100)) fail();
  return Object.freeze({ mailbox: value.mailbox, parentMessageId: value.parentMessageId,
    threadId: value.threadId, to: Object.freeze([...value.to]), cc: Object.freeze([...value.cc]),
    bcc: Object.freeze([...value.bcc]), subject: value.subject, body: value.body,
    inReplyTo: value.inReplyTo, references: Object.freeze([...value.references]) });
}
function envelopeDigest(value) {
  const e = createReplyEnvelope(value);
  // SHA256 of UTF-8 JSON.stringify of this fixed, domain-separated array.
  // Only the digest enters the receipt; the private draft is not audit content.
  return hash(['curavault.support.reply-envelope.v1', e.mailbox, e.parentMessageId,
    e.threadId, e.to, e.cc, e.bcc, e.subject, e.body, e.inReplyTo, e.references]);
}
function replyBinding(value) {
  exact(value, ['caseId', 'caseRevision', 'messageRevision', 'mailbox', 'epoch',
    'category', 'from', 'replyTo', 'aliasRevision', 'aliasAccepted', 'envelope']);
  if (!id(value.caseId) || !id(value.mailbox) || !counter(value.epoch) ||
      !counter(value.caseRevision) || !counter(value.messageRevision) || !counter(value.aliasRevision) ||
      !categories.includes(value.category) || value.aliasAccepted !== true ||
      value.from !== 'support@curavault.app' || value.replyTo !== value.from) fail();
  const immutableDigest = envelopeDigest(value.envelope);
  if (value.envelope.mailbox !== value.mailbox) fail();
  // Canonical allowlisted order; no content/addresses enter synthetic receipts.
  return hash([value.caseId, value.caseRevision, value.messageRevision, value.mailbox,
    value.epoch, value.category, value.from, value.replyTo, value.aliasRevision,
    value.aliasAccepted, immutableDigest]);
}
function approveReply(binding, context) {
  actor(context, restricted(binding.category));
  return Object.freeze({ phase: 'approved', binding: replyBinding(binding), approvedBy: context.id });
}
function reserveReply(receipt, binding, context) {
  exact(receipt, ['phase', 'binding', 'approvedBy']);
  actor(context, restricted(binding.category));
  if (receipt.phase !== 'approved' || receipt.binding !== replyBinding(binding) ||
      receipt.approvedBy !== context.id) fail();
  // Returns an inert model state; a real DB CAS must consume approval once.
  return Object.freeze({ ...receipt, phase: 'reserved' });
}
function recordReplyOutcome(receipt, outcome) {
  exact(receipt, ['phase', 'binding', 'approvedBy']);
  if (receipt.phase !== 'reserved' || !digest(receipt.binding) || !id(receipt.approvedBy) ||
      !['confirmed', 'uncertain'].includes(outcome)) fail();
  return { ...receipt, phase: outcome };
}

module.exports = { planSyncCommit, transitionCase, createReplyEnvelope, approveReply, reserveReply, recordReplyOutcome };

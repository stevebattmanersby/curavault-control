'use strict';

const assert = require('node:assert/strict');
const { mkdtempSync, rmSync, rmdirSync } = require('node:fs');
const { tmpdir } = require('node:os');
const { join } = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const { test } = require('node:test');
const { approveReply, createReplyEnvelope, reserveReply } = require('./contract.cjs');

const owner = { id: 'fixture-owner', role: 'owner', active: true, aal: 'aal2' };
const support = { ...owner, id: 'fixture-support', role: 'support' };
const route = 'support@curavault.app';

function draft(parent = 'fixture-parent') {
  const mailbox = 'fixture-mailbox';
  return {
    mailbox, caseId: 'fixture-case', caseRevision: 1, messageRevision: 1,
    epoch: 1, aliasRevision: 1, aliasAccepted: true, category: 'general',
    from: route, replyTo: route,
    envelope: createReplyEnvelope({
      mailbox, parentMessageId: parent, threadId: 'fixture-thread',
      to: ['operator@example.invalid'], cc: [], bcc: [],
      subject: 'Fixture subject', body: 'Fixture body',
      inReplyTo: '<fixture@example.invalid>', references: [],
    }),
  };
}

// Test-only on-disk fixture. SQL and caller assertions here are neither a
// production schema nor an authorization mechanism. Simulated dispatch has no
// transport. Only the binding digest and categorical state are audit evidence.
function fixture(t) {
  const directory = mkdtempSync(join(process.env.CV_CONTROL_OUTBOX_TEMP || tmpdir(),
    'cv-control-outbox-'));
  const file = join(directory, 'witness.sqlite');
  const connections = new Set();
  function open() {
    const db = new DatabaseSync(file);
    connections.add(db);
    return db;
  }
  function close(db) {
    connections.delete(db);
    db.close();
  }
  t.after(() => {
    for (const db of connections) close(db);
    for (const suffix of ['', '-journal', '-wal', '-shm']) {
      rmSync(file + suffix, { force: true });
    }
    rmdirSync(directory);
  });
  const db = open();
  db.exec(`
    CREATE TABLE outbox (
      intent TEXT PRIMARY KEY,
      mailbox TEXT NOT NULL,
      parent TEXT NOT NULL,
      digest TEXT NOT NULL,
      approver TEXT NOT NULL,
      phase TEXT NOT NULL CHECK(phase IN ('reserved', 'claimed', 'uncertain', 'confirmed')),
      UNIQUE(mailbox, parent)
    );
    CREATE TABLE audit (
      seq INTEGER PRIMARY KEY,
      event TEXT NOT NULL CHECK(event IN ('reserved', 'claimed', 'uncertain', 'confirmed')),
      digest TEXT NOT NULL,
      actor TEXT NOT NULL
    );
  `);
  return { db, close, open };
}

function transaction(db, work) {
  db.exec('BEGIN IMMEDIATE');
  try {
    const result = work();
    db.exec('COMMIT');
    return result;
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  }
}

function audit(db, event, digest, actor) {
  db.prepare('INSERT INTO audit (event, digest, actor) VALUES (?, ?, ?)')
    .run(event, digest, actor);
}

function reserve(db, intent, approval, binding, actor) {
  return transaction(db, () => {
    const receipt = reserveReply(approval, binding, actor);
    db.prepare(`INSERT INTO outbox (intent, mailbox, parent, digest, approver, phase)
      VALUES (?, ?, ?, ?, ?, 'reserved')`)
      .run(intent, binding.mailbox, binding.envelope.parentMessageId,
        receipt.binding, receipt.approvedBy);
    audit(db, 'reserved', receipt.binding, receipt.approvedBy);
  });
}

function claim(db, intent, current, actor) {
  return transaction(db, () => {
    const fresh = approveReply(current, actor);
    const result = db.prepare(`UPDATE outbox SET phase = 'claimed'
      WHERE intent = ? AND phase = 'reserved' AND digest = ? AND approver = ?`)
      .run(intent, fresh.binding, fresh.approvedBy);
    if (result.changes !== 1) return false;
    audit(db, 'claimed', fresh.binding, fresh.approvedBy);
    return true;
  });
}

function markInterrupted(db) {
  return transaction(db, () => {
    const rows = db.prepare(`UPDATE outbox SET phase = 'uncertain'
      WHERE phase = 'claimed' RETURNING digest`).all();
    for (const row of rows) audit(db, 'uncertain', row.digest, 'fixture-recovery-worker');
    return rows.length;
  });
}

test('one claim survives database reopen and an interrupted claim excludes a fresh approval', t => {
  const { db: first, open, close } = fixture(t);
  const binding = draft();
  reserve(first, 'fixture-intent-1', approveReply(binding, owner), binding, owner);
  const second = open();
  assert.equal(claim(first, 'fixture-intent-1', binding, owner), true);
  assert.equal(claim(second, 'fixture-intent-1', binding, owner), false);
  close(first);
  close(second);

  const restarted = open();
  assert.equal(markInterrupted(restarted), 1);
  assert.equal(markInterrupted(restarted), 0);
  assert.equal(claim(restarted, 'fixture-intent-1', binding, owner), false);
  const edited = { ...binding, caseRevision: 2, messageRevision: 2 };
  assert.throws(() =>
    reserve(restarted, 'fixture-intent-2', approveReply(edited, owner), edited, owner),
  /UNIQUE constraint failed/);
  const auditTrail = restarted.prepare('SELECT event, digest, actor FROM audit ORDER BY seq').all();
  assert.deepEqual(auditTrail.map(row => row.event), ['reserved', 'claimed', 'uncertain']);
  assert.doesNotMatch(JSON.stringify(auditTrail), /Fixture (?:subject|body)|example\.invalid|support@|fixture-parent/);
});

test('a reservation alone never implies sending and current authorization still gates a claim', t => {
  const { db, open, close } = fixture(t);
  const binding = draft();
  reserve(db, 'fixture-intent-1', approveReply(binding, owner), binding, owner);
  close(db);
  const restarted = open();
  assert.equal(markInterrupted(restarted), 0);
  assert.throws(() => claim(restarted, 'fixture-intent-1', binding, { ...owner, aal: 'aal1' }),
    /support_contract_refused/);
  assert.equal(claim(restarted, 'fixture-intent-1', binding, support), false);
  assert.equal(claim(restarted, 'fixture-intent-1', { ...binding, epoch: 2 }, owner), false);
  assert.equal(claim(restarted, 'fixture-intent-1', {
    ...binding, caseRevision: 2, category: 'privacy',
  }, owner), false);
  assert.equal(restarted.prepare('SELECT phase FROM outbox').get().phase, 'reserved');
});

test('an audit failure rolls back the claim and emits no dispatch authorization', t => {
  const { db } = fixture(t);
  const binding = draft();
  reserve(db, 'fixture-intent-1', approveReply(binding, owner), binding, owner);
  db.exec(`CREATE TRIGGER reject_claim_audit BEFORE INSERT ON audit
    WHEN NEW.event = 'claimed' BEGIN SELECT RAISE(ABORT, 'fixture audit unavailable'); END;`);
  assert.throws(() => claim(db, 'fixture-intent-1', binding, owner), /fixture audit unavailable/);
  assert.equal(db.prepare('SELECT phase FROM outbox').get().phase, 'reserved');
  assert.deepEqual(db.prepare('SELECT event FROM audit ORDER BY seq').all().map(row => row.event),
    ['reserved']);
});

import assert from 'node:assert/strict';
import test from 'node:test';
import { classifyEmail, groupMessagesBySender, parseListUnsubscribe } from '../src/classifier.js';
import { connectAccount, executeBulkAction, scanInbox } from '../src/imapService.js';
import { detectProvider } from '../src/providers.js';

test('detectProvider resolves Gmail, Outlook, Yahoo, iCloud, and custom domains', () => {
  const gmail = detectProvider('nagaraj@gmail.com');
  assert.equal(gmail.host, 'imap.gmail.com');
  assert.equal(gmail.port, 993);

  const outlook = detectProvider('user@outlook.com');
  assert.equal(outlook.host, 'outlook.office365.com');

  const custom = detectProvider('hello@mycompany.io');
  assert.equal(custom.host, 'imap.mycompany.io');
  assert.equal(custom.detected, false);
});

test('parseListUnsubscribe extracts http and mailto links', () => {
  const parsed = parseListUnsubscribe('<https://example.com/unsub>, <mailto:unsub@example.com>');
  assert.equal(parsed.httpUrl, 'https://example.com/unsub');
  assert.equal(parsed.mailto, 'unsub@example.com');
});

test('classifyEmail categorizes marketing, newsletters, social, unwanted, and other', () => {
  assert.equal(
    classifyEmail({
      fromEmail: 'deals@store.com',
      subject: 'Flash Deal: 50% off today only',
      listUnsubscribe: '<https://store.com/unsub>'
    }).category,
    'marketing'
  );

  assert.equal(
    classifyEmail({
      fromEmail: 'digest@tech.com',
      subject: 'Weekly Digest #42',
      listId: '<tech.digest>'
    }).category,
    'newsletter'
  );

  assert.equal(
    classifyEmail({
      fromEmail: 'notifications@linkedin.com',
      subject: '5 people viewed your profile'
    }).category,
    'social'
  );

  assert.equal(
    classifyEmail({
      fromEmail: 'winner@airdrop.xyz',
      subject: 'Claim your prize now'
    }).category,
    'unwanted'
  );

  assert.equal(
    classifyEmail({
      fromEmail: 'alice@company.com',
      subject: 'Project sync tomorrow at 10am'
    }).category,
    'other'
  );
});

test('groupMessagesBySender groups and sorts senders by message count', () => {
  const senders = groupMessagesBySender([
    { uid: 1, fromEmail: 'a@x.com', fromName: 'A', subject: 'S1', category: 'marketing', size: 100, seen: false },
    { uid: 2, fromEmail: 'b@x.com', fromName: 'B', subject: 'S2', category: 'other', size: 200, seen: true },
    { uid: 3, fromEmail: 'a@x.com', fromName: 'A', subject: 'S3', category: 'marketing', size: 150, seen: true }
  ]);
  assert.equal(senders.length, 2);
  assert.equal(senders[0].senderEmail, 'a@x.com');
  assert.equal(senders[0].count, 2);
  assert.equal(senders[0].unreadCount, 1);
  assert.equal(senders[0].totalSizeBytes, 250);
});

test('demo session scan and bulk trash reduce message count', async () => {
  const { sessionId } = await connectAccount({ demo: true, email: 'test@gmail.com' });
  const before = await scanInbox(sessionId);
  assert.ok(before.summary.total > 50);

  const firstSender = before.senders[0];
  const res = await executeBulkAction(sessionId, {
    action: 'trash',
    senderEmails: [firstSender.senderEmail]
  });
  assert.equal(res.affectedCount, firstSender.count);

  const after = await scanInbox(sessionId);
  assert.equal(after.summary.total, before.summary.total - firstSender.count);
});

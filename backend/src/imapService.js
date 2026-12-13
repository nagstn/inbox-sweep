import crypto from 'node:crypto';
import { ImapFlow } from 'imapflow';
import { classifyEmail, groupMessagesBySender } from './classifier.js';
import { createDemoMessages } from './demoData.js';
import { detectProvider } from './providers.js';

const sessions = new Map();

function extractHeaderValue(headersBuffer, headerName) {
  if (!headersBuffer) return '';
  const raw = Buffer.isBuffer(headersBuffer)
    ? headersBuffer.toString('utf8')
    : String(headersBuffer);
  const regex = new RegExp(`^${headerName}:\\s*(.+)$`, 'im');
  const match = raw.match(regex);
  return match ? match[1].trim() : '';
}

function buildSummary(messages, senders) {
  const counts = {
    total: messages.length,
    marketing: 0,
    newsletter: 0,
    social: 0,
    unwanted: 0,
    other: 0,
    cleanable: 0,
    totalSizeBytes: 0,
    cleanableSizeBytes: 0
  };

  for (const m of messages) {
    counts[m.category] = (counts[m.category] || 0) + 1;
    counts.totalSizeBytes += m.size || 0;
    if (m.category !== 'other') {
      counts.cleanable += 1;
      counts.cleanableSizeBytes += m.size || 0;
    }
  }

  return {
    ...counts,
    senderCount: senders.length
  };
}

function createImapClient(config) {
  return new ImapFlow({
    host: config.host,
    port: Number(config.port) || 993,
    secure: config.secure !== false,
    tls: config.allowSelfSigned ? { rejectUnauthorized: false } : undefined,
    auth: {
      user: config.email,
      pass: config.password
    },
    logger: false,
    connectionTimeout: 15000,
    greetingTimeout: 10000
  });
}

export async function connectAccount({
  email,
  password,
  host,
  port,
  secure,
  allowSelfSigned = false,
  demo = false
}) {
  if (demo) {
    const sessionId = crypto.randomUUID();
    const demoEmail = email?.trim() || 'demo.user@gmail.com';
    const messages = createDemoMessages();
    sessions.set(sessionId, {
      id: sessionId,
      isDemo: true,
      email: demoEmail,
      providerName: 'Demo Inbox (Simulated)',
      demoMessages: messages,
      lastScanMessages: messages,
      createdAt: Date.now()
    });

    return {
      sessionId,
      account: {
        email: demoEmail,
        providerName: 'Demo Inbox (Simulated)',
        isDemo: true
      }
    };
  }

  if (!email || !password) {
    throw new Error('Email address and password (or App Password) are required.');
  }

  const detected = detectProvider(email);
  const resolvedHost = host?.trim() || detected.host;
  // Google App Passwords are often copied with spaces (e.g. "abcd efgh ijkl mnop");
  // normalize 16-char Gmail app passwords automatically.
  const normalizedPassword =
    resolvedHost === 'imap.gmail.com' && password.replace(/\s+/g, '').length === 16
      ? password.replace(/\s+/g, '')
      : password;

  const config = {
    email: detected.email,
    password: normalizedPassword,
    host: resolvedHost,
    port: port ? Number(port) : detected.port,
    secure: typeof secure === 'boolean' ? secure : detected.secure,
    allowSelfSigned: Boolean(allowSelfSigned)
  };

  const client = createImapClient(config);
  try {
    await client.connect();
    await client.logout();
  } catch (err) {
    const detail = err.responseText || err.message || 'Check your email, password/App Password, and IMAP settings.';
    throw new Error(`Could not connect to ${config.host}:${config.port}. ${detail}`);
  }

  const sessionId = crypto.randomUUID();
  sessions.set(sessionId, {
    id: sessionId,
    isDemo: false,
    email: config.email,
    providerName: detected.name,
    config,
    lastScanMessages: [],
    createdAt: Date.now()
  });

  return {
    sessionId,
    account: {
      email: config.email,
      providerName: detected.name,
      host: config.host,
      port: config.port,
      isDemo: false
    }
  };
}

export function disconnectAccount(sessionId) {
  return sessions.delete(sessionId);
}

export function getSession(sessionId) {
  const session = sessions.get(sessionId);
  if (!session) {
    const err = new Error('Session expired or not found. Please reconnect your email account.');
    err.status = 401;
    throw err;
  }
  return session;
}

export async function scanInbox(sessionId, { limit = 200, folder = 'INBOX' } = {}) {
  const session = getSession(sessionId);

  if (session.isDemo) {
    const messages = session.demoMessages.slice(0, limit);
    session.lastScanMessages = messages;
    const senders = groupMessagesBySender(messages);
    return {
      account: {
        email: session.email,
        providerName: session.providerName,
        isDemo: true
      },
      folder,
      summary: buildSummary(messages, senders),
      senders
    };
  }

  const client = createImapClient(session.config);
  const messages = [];

  try {
    await client.connect();
    const lock = await client.getMailboxLock(folder);
    try {
      const total = client.mailbox.exists || 0;
      if (total > 0) {
        const startSeq = Math.max(1, total - limit + 1);
        const range = `${startSeq}:${total}`;

        for await (const msg of client.fetch(range, {
          uid: true,
          envelope: true,
          flags: true,
          size: true,
          headers: ['list-unsubscribe', 'precedence', 'list-id']
        })) {
          const from = msg.envelope?.from?.[0] || {};
          const fromEmail = from.address || '';
          const fromName = from.name || fromEmail;
          const subject = msg.envelope?.subject || '(No Subject)';
          const listUnsubscribe = extractHeaderValue(msg.headers, 'list-unsubscribe');
          const precedence = extractHeaderValue(msg.headers, 'precedence');
          const listId = extractHeaderValue(msg.headers, 'list-id');

          const classification = classifyEmail({
            fromEmail,
            fromName,
            subject,
            listUnsubscribe,
            precedence,
            listId
          });

          messages.push({
            uid: msg.uid,
            fromName,
            fromEmail,
            subject,
            date: msg.envelope?.date ? new Date(msg.envelope.date).toISOString() : null,
            seen: msg.flags?.has('\\Seen') || false,
            size: msg.size || 0,
            category: classification.category,
            reason: classification.reason,
            unsubscribe: classification.unsubscribe
          });
        }
      }
    } finally {
      lock.release();
    }
    await client.logout();
  } catch (err) {
    throw new Error(`Failed to scan ${folder}: ${err.responseText || err.message}`);
  }

  messages.sort((a, b) => new Date(b.date || 0) - new Date(a.date || 0));
  session.lastScanMessages = messages;
  const senders = groupMessagesBySender(messages);

  return {
    account: {
      email: session.email,
      providerName: session.providerName,
      isDemo: false
    },
    folder,
    summary: buildSummary(messages, senders),
    senders
  };
}

async function findSpecialMailbox(client, specialUseFlag, fallbackNames) {
  const list = await client.list();
  const byFlag = list.find((mb) => mb.specialUse === specialUseFlag);
  if (byFlag) return byFlag.path;

  const byName = list.find((mb) =>
    fallbackNames.some((name) => mb.path.toLowerCase() === name.toLowerCase())
  );
  return byName ? byName.path : null;
}

export async function executeBulkAction(
  sessionId,
  { action, senderEmails = [], uids = [], folder = 'INBOX' }
) {
  const session = getSession(sessionId);
  const normalizedSenders = new Set(senderEmails.map((s) => s.toLowerCase()));

  let targetUids = [...uids];
  if (normalizedSenders.size > 0) {
    const matched = session.lastScanMessages
      .filter((m) => normalizedSenders.has((m.fromEmail || '').toLowerCase()))
      .map((m) => m.uid);
    targetUids = [...new Set([...targetUids, ...matched])];
  }

  if (targetUids.length === 0) {
    return { success: true, action, affectedCount: 0 };
  }

  const targetSet = new Set(targetUids);

  if (session.isDemo) {
    if (action === 'mark_read') {
      for (const m of session.demoMessages) {
        if (targetSet.has(m.uid)) m.seen = true;
      }
    } else if (action === 'trash' || action === 'archive') {
      session.demoMessages = session.demoMessages.filter((m) => !targetSet.has(m.uid));
    } else {
      throw new Error(`Unsupported action: ${action}`);
    }

    return {
      success: true,
      action,
      affectedCount: targetUids.length
    };
  }

  const client = createImapClient(session.config);
  try {
    await client.connect();
    const lock = await client.getMailboxLock(folder);
    try {
      if (action === 'mark_read') {
        await client.messageFlagsAdd(targetUids, ['\\Seen'], { uid: true });
      } else if (action === 'trash') {
        const trashBox = await findSpecialMailbox(client, '\\Trash', ['Trash', '[Gmail]/Trash', 'Deleted Items', 'Deleted']);
        if (trashBox && trashBox !== folder) {
          await client.messageMove(targetUids, trashBox, { uid: true });
        } else {
          await client.messageDelete(targetUids, { uid: true });
        }
      } else if (action === 'archive') {
        const archiveBox = await findSpecialMailbox(client, '\\Archive', ['Archive', '[Gmail]/All Mail']);
        if (archiveBox && archiveBox !== folder) {
          await client.messageMove(targetUids, archiveBox, { uid: true });
        } else {
          throw new Error('No Archive folder found on this IMAP server.');
        }
      } else {
        throw new Error(`Unsupported action: ${action}`);
      }
    } finally {
      lock.release();
    }
    await client.logout();
  } catch (err) {
    throw new Error(`Bulk ${action} failed: ${err.responseText || err.message}`);
  }

  return {
    success: true,
    action,
    affectedCount: targetUids.length
  };
}

export async function unsubscribeSender(sessionId, { senderEmail }) {
  const session = getSession(sessionId);
  const normalized = String(senderEmail || '').toLowerCase();
  const match = session.lastScanMessages.find(
    (m) => (m.fromEmail || '').toLowerCase() === normalized && (m.unsubscribe?.httpUrl || m.unsubscribe?.mailto)
  );

  if (!match) {
    return {
      success: false,
      message: 'No List-Unsubscribe header found for this sender. You can still bulk-delete their emails.'
    };
  }

  const { httpUrl, mailto } = match.unsubscribe;
  if (session.isDemo) {
    return {
      success: true,
      method: httpUrl ? 'http' : 'mailto',
      target: httpUrl || mailto,
      message: `Unsubscribe request simulated for ${normalized}.`
    };
  }

  if (httpUrl) {
    try {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 8000);
      const res = await fetch(httpUrl, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: 'List-Unsubscribe=One-Click',
        signal: controller.signal
      });
      clearTimeout(timeout);

      return {
        success: res.ok || res.status < 400,
        method: 'http',
        target: httpUrl,
        statusCode: res.status,
        message: res.ok
          ? `One-click unsubscribe sent to ${normalized}.`
          : `Server returned status ${res.status}. Open the unsubscribe link in browser to confirm.`
      };
    } catch {
      return {
        success: false,
        method: 'http',
        target: httpUrl,
        message: 'Could not reach one-click endpoint automatically. Open the link in your browser.'
      };
    }
  }

  return {
    success: true,
    method: 'mailto',
    target: mailto,
    message: `Unsubscribe via email address: ${mailto}`
  };
}

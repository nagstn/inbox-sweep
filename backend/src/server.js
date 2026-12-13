import 'dotenv/config';
import cors from 'cors';
import express from 'express';
import {
  connectAccount,
  disconnectAccount,
  executeBulkAction,
  scanInbox,
  unsubscribeSender
} from './imapService.js';
import { detectProvider } from './providers.js';

const app = express();
const PORT = Number(process.env.PORT || 3001);

app.use(cors());
app.use(express.json({ limit: '1mb' }));

function getSessionId(req) {
  return req.headers['x-session-id'] || req.query.sessionId || '';
}

app.get('/health', (_req, res) => {
  res.json({ ok: true, service: 'inbox-sweep-backend' });
});

app.post('/api/providers/detect', (req, res) => {
  try {
    const info = detectProvider(req.body?.email);
    res.json(info);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/api/auth/connect', async (req, res) => {
  try {
    const result = await connectAccount(req.body || {});
    res.json(result);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

app.post('/api/auth/disconnect', (req, res) => {
  const sessionId = getSessionId(req);
  const removed = disconnectAccount(sessionId);
  res.json({ ok: true, removed });
});

app.get('/api/emails/scan', async (req, res) => {
  try {
    const sessionId = getSessionId(req);
    const limit = Math.min(Math.max(Number(req.query.limit) || 200, 10), 500);
    const folder = String(req.query.folder || 'INBOX');
    const data = await scanInbox(sessionId, { limit, folder });
    res.json(data);
  } catch (err) {
    res.status(err.status || 400).json({ error: err.message });
  }
});

app.post('/api/emails/bulk-action', async (req, res) => {
  try {
    const sessionId = getSessionId(req);
    const { action, senderEmails, uids, folder } = req.body || {};
    const result = await executeBulkAction(sessionId, {
      action,
      senderEmails: Array.isArray(senderEmails) ? senderEmails : [],
      uids: Array.isArray(uids) ? uids : [],
      folder: folder || 'INBOX'
    });
    res.json(result);
  } catch (err) {
    res.status(err.status || 400).json({ error: err.message });
  }
});

app.post('/api/emails/unsubscribe', async (req, res) => {
  try {
    const sessionId = getSessionId(req);
    const result = await unsubscribeSender(sessionId, {
      senderEmail: req.body?.senderEmail
    });
    res.json(result);
  } catch (err) {
    res.status(err.status || 400).json({ error: err.message });
  }
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`InboxSweep backend listening on http://0.0.0.0:${PORT}`);
});

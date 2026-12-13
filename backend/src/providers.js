const KNOWN_PROVIDERS = {
  'gmail.com': {
    name: 'Gmail',
    host: 'imap.gmail.com',
    port: 993,
    secure: true,
    authHint: 'Use a 16-character Google App Password (requires 2-Step Verification enabled in your Google Account).'
  },
  'googlemail.com': {
    name: 'Gmail',
    host: 'imap.gmail.com',
    port: 993,
    secure: true,
    authHint: 'Use a 16-character Google App Password (requires 2-Step Verification enabled).'
  },
  'outlook.com': {
    name: 'Outlook / Microsoft 365',
    host: 'outlook.office365.com',
    port: 993,
    secure: true,
    authHint: 'Use your Microsoft account password or an App Password if 2FA is enabled.'
  },
  'hotmail.com': {
    name: 'Outlook / Hotmail',
    host: 'outlook.office365.com',
    port: 993,
    secure: true,
    authHint: 'Use your Microsoft account password or an App Password if 2FA is enabled.'
  },
  'live.com': {
    name: 'Outlook / Live',
    host: 'outlook.office365.com',
    port: 993,
    secure: true,
    authHint: 'Use your Microsoft account password or an App Password if 2FA is enabled.'
  },
  'yahoo.com': {
    name: 'Yahoo Mail',
    host: 'imap.mail.yahoo.com',
    port: 993,
    secure: true,
    authHint: 'Generate an App Password under Yahoo Account Security settings.'
  },
  'icloud.com': {
    name: 'iCloud Mail',
    host: 'imap.mail.me.com',
    port: 993,
    secure: true,
    authHint: 'Generate an App-Specific Password at appleid.apple.com.'
  },
  'me.com': {
    name: 'iCloud Mail',
    host: 'imap.mail.me.com',
    port: 993,
    secure: true,
    authHint: 'Generate an App-Specific Password at appleid.apple.com.'
  },
  'zoho.com': {
    name: 'Zoho Mail',
    host: 'imap.zoho.com',
    port: 993,
    secure: true,
    authHint: 'Use your Zoho password or an App-Specific Password if MFA is enabled.'
  },
  'fastmail.com': {
    name: 'Fastmail',
    host: 'imap.fastmail.com',
    port: 993,
    secure: true,
    authHint: 'Create an IMAP App Password in Fastmail Settings -> Privacy & Security.'
  },
  'aol.com': {
    name: 'AOL Mail',
    host: 'imap.aol.com',
    port: 993,
    secure: true,
    authHint: 'Generate an App Password in AOL Account Security.'
  },
  'gmx.com': {
    name: 'GMX Mail',
    host: 'imap.gmx.com',
    port: 993,
    secure: true,
    authHint: 'Enable IMAP access in GMX Mail settings and use your password.'
  }
};

/**
 * Detects IMAP configuration from any email address.
 * Falls back to `imap.<domain>:993` for custom/company domains.
 */
export function detectProvider(email) {
  const normalized = String(email || '').trim().toLowerCase();
  const atIndex = normalized.lastIndexOf('@');
  if (atIndex < 1 || atIndex === normalized.length - 1) {
    throw new Error('Please enter a valid email address.');
  }

  const domain = normalized.slice(atIndex + 1);
  if (KNOWN_PROVIDERS[domain]) {
    return {
      email: normalized,
      domain,
      detected: true,
      ...KNOWN_PROVIDERS[domain]
    };
  }

  return {
    email: normalized,
    domain,
    detected: false,
    name: `Custom IMAP (${domain})`,
    host: `imap.${domain}`,
    port: 993,
    secure: true,
    authHint: `Enter your IMAP password for ${domain}. You can override the IMAP host/port in Advanced Settings if your domain uses a custom mail server (e.g., Google Workspace uses imap.gmail.com).`
  };
}

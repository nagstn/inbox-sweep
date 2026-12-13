const MARKETING_SENDER_PREFIXES = [
  'promo',
  'promos',
  'promotions',
  'marketing',
  'offers',
  'deals',
  'sales',
  'store',
  'shop',
  'hello',
  'team',
  'campaigns'
];

const NEWSLETTER_SENDER_PREFIXES = [
  'newsletter',
  'digest',
  'weekly',
  'daily',
  'news',
  'editorial',
  'substack',
  'updates'
];

const SOCIAL_DOMAINS = [
  'linkedin.com',
  'facebookmail.com',
  'twitter.com',
  'x.com',
  'instagram.com',
  'tiktok.com',
  'github.com',
  'discord.com',
  'slack.com',
  'redditmail.com',
  'pinterest.com'
];

const MARKETING_KEYWORDS = [
  '% off',
  'discount',
  'sale',
  'flash deal',
  'limited time',
  'free shipping',
  'promo code',
  'coupon',
  'black friday',
  'cyber monday',
  'special offer',
  'exclusive deal',
  'save up to',
  'shop now',
  'buy now',
  'clearance',
  'deal of the day'
];

const NEWSLETTER_KEYWORDS = [
  'newsletter',
  'weekly digest',
  'daily digest',
  'issue #',
  'edition',
  'roundup',
  'top stories',
  'curated',
  'what you missed'
];

const UNWANTED_KEYWORDS = [
  'crypto',
  'lottery',
  'winner',
  'claim your prize',
  'urgent reply',
  'seo services',
  'lead generation',
  'quick question',
  'cold outreach',
  'free trial expiring',
  'act now',
  'wire transfer',
  'guaranteed roi',
  'boost your ranking'
];

/**
 * Parses List-Unsubscribe header into HTTP and mailto targets.
 */
export function parseListUnsubscribe(headerValue) {
  if (!headerValue) return { httpUrl: null, mailto: null };
  const text = Array.isArray(headerValue) ? headerValue.join(', ') : String(headerValue);
  const matches = [...text.matchAll(/<([^>]+)>/g)].map((m) => m[1].trim());
  let httpUrl = null;
  let mailto = null;

  for (const item of matches) {
    if (!httpUrl && (item.startsWith('https://') || item.startsWith('http://'))) {
      httpUrl = item;
    } else if (!mailto && item.toLowerCase().startsWith('mailto:')) {
      mailto = item.slice(7);
    }
  }
  return { httpUrl, mailto };
}

/**
 * Classifies an email message into marketing, newsletter, social, unwanted, or other.
 */
export function classifyEmail({
  fromEmail = '',
  fromName = '',
  subject = '',
  listUnsubscribe = '',
  precedence = '',
  listId = ''
}) {
  const emailLower = fromEmail.toLowerCase();
  const [localPart = '', domain = ''] = emailLower.split('@');
  const subjectLower = subject.toLowerCase();
  const nameLower = fromName.toLowerCase();
  const combined = `${subjectLower} ${nameLower}`;

  const unsubscribe = parseListUnsubscribe(listUnsubscribe);
  const hasUnsubscribe = Boolean(unsubscribe.httpUrl || unsubscribe.mailto);
  const isBulkPrecedence = ['bulk', 'list', 'junk'].includes(String(precedence).toLowerCase());

  if (UNWANTED_KEYWORDS.some((kw) => combined.includes(kw))) {
    return {
      category: 'unwanted',
      reason: 'Matches unwanted/cold-outreach keywords',
      unsubscribe
    };
  }

  if (SOCIAL_DOMAINS.some((d) => domain === d || domain.endsWith(`.${d}`))) {
    return {
      category: 'social',
      reason: `Social/platform notification from ${domain}`,
      unsubscribe
    };
  }

  if (
    MARKETING_KEYWORDS.some((kw) => combined.includes(kw)) ||
    MARKETING_SENDER_PREFIXES.some((p) => localPart.includes(p))
  ) {
    return {
      category: 'marketing',
      reason: hasUnsubscribe ? 'Promotional content with unsubscribe link' : 'Promotional sender or subject',
      unsubscribe
    };
  }

  if (
    Boolean(listId) ||
    NEWSLETTER_KEYWORDS.some((kw) => combined.includes(kw)) ||
    NEWSLETTER_SENDER_PREFIXES.some((p) => localPart.includes(p))
  ) {
    return {
      category: 'newsletter',
      reason: 'Mailing list or newsletter digest',
      unsubscribe
    };
  }

  if (hasUnsubscribe || isBulkPrecedence || localPart.includes('noreply') || localPart.includes('no-reply')) {
    return {
      category: 'marketing',
      reason: 'Bulk / automated sender with unsubscribe header',
      unsubscribe
    };
  }

  return {
    category: 'other',
    reason: 'Direct or transactional email',
    unsubscribe
  };
}

/**
 * Groups classified messages by sender email for bulk cleaning.
 */
export function groupMessagesBySender(messages) {
  const map = new Map();

  for (const msg of messages) {
    const key = (msg.fromEmail || 'unknown@unknown').toLowerCase();
    if (!map.has(key)) {
      map.set(key, {
        senderEmail: key,
        senderName: msg.fromName || key,
        domain: key.includes('@') ? key.split('@')[1] : '',
        category: msg.category,
        count: 0,
        unreadCount: 0,
        totalSizeBytes: 0,
        latestDate: msg.date,
        unsubscribe: msg.unsubscribe,
        uids: [],
        sampleSubjects: []
      });
    }

    const group = map.get(key);
    group.count += 1;
    if (!msg.seen) group.unreadCount += 1;
    group.totalSizeBytes += msg.size || 0;
    group.uids.push(msg.uid);

    if (msg.date && (!group.latestDate || new Date(msg.date) > new Date(group.latestDate))) {
      group.latestDate = msg.date;
    }

    if (msg.unsubscribe?.httpUrl && !group.unsubscribe?.httpUrl) {
      group.unsubscribe = msg.unsubscribe;
    }

    if (group.sampleSubjects.length < 3 && msg.subject) {
      group.sampleSubjects.push(msg.subject);
    }

    // Prefer non-'other' category if any message from sender is promotional/unwanted
    if (group.category === 'other' && msg.category !== 'other') {
      group.category = msg.category;
    }
  }

  return [...map.values()].sort((a, b) => b.count - a.count);
}

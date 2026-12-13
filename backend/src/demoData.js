import { classifyEmail } from './classifier.js';

const NOW = Date.now();
const hoursAgo = (h) => new Date(NOW - h * 3600 * 1000).toISOString();

const RAW_DEMO_SENDERS = [
  {
    fromName: 'Amazon Deals',
    fromEmail: 'deals-promo@amazon.com',
    count: 14,
    sizeEach: 84000,
    listUnsubscribe: '<https://www.amazon.com/gp/gss/o/unsubscribe-demo>',
    subjects: [
      'Flash Deal: Up to 45% off Electronics today only',
      'Limited time offer: Save on Echo & Kindle bundles',
      'Weekend Clearance — Free shipping on your wishlist'
    ]
  },
  {
    fromName: 'Uber Eats',
    fromEmail: 'marketing@ubereats.com',
    count: 11,
    sizeEach: 62000,
    listUnsubscribe: '<https://ubereats.com/unsubscribe-demo>, <mailto:unsub@ubereats.com>',
    subjects: [
      '40% off your next 3 orders with promo code EAT40',
      'Special offer: Free delivery tonight only!',
      'Deals near you — Save up to \$15 on dinner'
    ]
  },
  {
    fromName: 'TLDR Newsletter',
    fromEmail: 'dan@tldrnewsletter.com',
    count: 9,
    sizeEach: 51000,
    listId: '<tldr.tldrnewsletter.com>',
    listUnsubscribe: '<https://tldr.tech/unsubscribe-demo>',
    subjects: [
      'TLDR Daily Digest: AI agents, Flutter 4 & Cloud news',
      'Issue #1402 — Top stories in tech this week',
      'TLDR Weekly Roundup: What you missed'
    ]
  },
  {
    fromName: 'LinkedIn Notifications',
    fromEmail: 'notifications-noreply@linkedin.com',
    count: 12,
    sizeEach: 43000,
    listUnsubscribe: '<https://www.linkedin.com/e/unsubscribe-demo>',
    subjects: [
      '14 people viewed your profile this week',
      'You appeared in 9 searches this week',
      'New job alert: Senior Mobile Engineer'
    ]
  },
  {
    fromName: 'GrowthLab Cold Outreach',
    fromEmail: 'alex@growthlab-seo-agency.io',
    count: 6,
    sizeEach: 18500,
    listUnsubscribe: '',
    subjects: [
      'Quick question about boosting your ranking on Google',
      'Guaranteed ROI: SEO services & lead generation',
      'Re: Cold outreach — following up on my last email'
    ]
  },
  {
    fromName: 'Shein Fashion',
    fromEmail: 'offers@shein.com',
    count: 10,
    sizeEach: 112000,
    listUnsubscribe: '<https://shein.com/unsubscribe-demo>',
    subjects: [
      'Black Friday Early Access: 60% off everything!',
      'Exclusive deal inside: New arrivals starting at \$4',
      'Shop now — Your coupon expires in 3 hours'
    ]
  },
  {
    fromName: 'CryptoVault Rewards',
    fromEmail: 'winner@cryptovault-airdrop.xyz',
    count: 4,
    sizeEach: 22000,
    listUnsubscribe: '',
    subjects: [
      'Claim your prize: 2.5 ETH airdrop waiting!',
      'Urgent reply required: Winner notification',
      'Act now before your wallet reward expires'
    ]
  },
  {
    fromName: 'Substack Weekly',
    fromEmail: 'digest@substack.com',
    count: 7,
    sizeEach: 58000,
    listId: '<weekly.substack.com>',
    listUnsubscribe: '<https://substack.com/unsubscribe-demo>',
    subjects: [
      'Weekly Digest: Top essays curated for you',
      'New edition: How mobile apps scale to millions',
      'Newsletter roundup: Engineering & Product'
    ]
  },
  {
    fromName: 'GitHub',
    fromEmail: 'notifications@github.com',
    count: 8,
    sizeEach: 29000,
    listUnsubscribe: '<https://github.com/notifications/unsubscribe-demo>',
    subjects: [
      '[inbox-sweep] Pull request #12 merged',
      'Security alert: Dependabot update available',
      'You were mentioned in flutter/flutter#14902'
    ]
  },
  {
    fromName: 'Chase Bank Alerts',
    fromEmail: 'alerts@chase.com',
    count: 3,
    sizeEach: 24000,
    listUnsubscribe: '',
    subjects: [
      'Your monthly statement is ready to view',
      'Direct deposit received: \$3,250.00',
      'Security notice: New sign-in from Android device'
    ]
  }
];

export function createDemoMessages() {
  const messages = [];
  let uid = 1001;
  let hourOffset = 1;

  for (const sender of RAW_DEMO_SENDERS) {
    for (let i = 0; i < sender.count; i++) {
      const subject = sender.subjects[i % sender.subjects.length];
      const classification = classifyEmail({
        fromEmail: sender.fromEmail,
        fromName: sender.fromName,
        subject,
        listUnsubscribe: sender.listUnsubscribe,
        listId: sender.listId || ''
      });

      messages.push({
        uid: uid++,
        fromName: sender.fromName,
        fromEmail: sender.fromEmail,
        subject,
        date: hoursAgo(hourOffset),
        seen: i > 2,
        size: sender.sizeEach + (i * 1234),
        category: classification.category,
        reason: classification.reason,
        unsubscribe: classification.unsubscribe
      });
      hourOffset += 3;
    }
  }

  return messages;
}

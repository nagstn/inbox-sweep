import 'package:flutter/material.dart';

enum EmailCategory {
  all('all', 'All', Icons.all_inbox_rounded, Color(0xFF334155)),
  marketing('marketing', 'Marketing', Icons.local_offer_rounded, Color(0xFFEA580C)),
  newsletter('newsletter', 'Newsletters', Icons.newspaper_rounded, Color(0xFF2563EB)),
  social('social', 'Social', Icons.groups_rounded, Color(0xFF7C3AED)),
  unwanted('unwanted', 'Unwanted', Icons.report_gmailerrorred_rounded, Color(0xFFDC2626)),
  other('other', 'Primary / Other', Icons.mail_outline_rounded, Color(0xFF059669));

  const EmailCategory(this.apiValue, this.label, this.icon, this.color);

  final String apiValue;
  final String label;
  final IconData icon;
  final Color color;

  static EmailCategory fromApi(String? value) {
    return EmailCategory.values.firstWhere(
      (c) => c.apiValue == value,
      orElse: () => EmailCategory.other,
    );
  }
}

class ProviderDetection {
  const ProviderDetection({
    required this.email,
    required this.domain,
    required this.detected,
    required this.name,
    required this.host,
    required this.port,
    required this.secure,
    required this.authHint,
  });

  factory ProviderDetection.fromJson(Map<String, dynamic> json) {
    return ProviderDetection(
      email: json['email'] as String? ?? '',
      domain: json['domain'] as String? ?? '',
      detected: json['detected'] as bool? ?? false,
      name: json['name'] as String? ?? 'Custom IMAP',
      host: json['host'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? 993,
      secure: json['secure'] as bool? ?? true,
      authHint: json['authHint'] as String? ?? '',
    );
  }

  final String email;
  final String domain;
  final bool detected;
  final String name;
  final String host;
  final int port;
  final bool secure;
  final String authHint;
}

class InboxSummary {
  const InboxSummary({
    required this.total,
    required this.marketing,
    required this.newsletter,
    required this.social,
    required this.unwanted,
    required this.other,
    required this.cleanable,
    required this.totalSizeBytes,
    required this.cleanableSizeBytes,
    required this.senderCount,
  });

  factory InboxSummary.fromJson(Map<String, dynamic> json) {
    return InboxSummary(
      total: (json['total'] as num?)?.toInt() ?? 0,
      marketing: (json['marketing'] as num?)?.toInt() ?? 0,
      newsletter: (json['newsletter'] as num?)?.toInt() ?? 0,
      social: (json['social'] as num?)?.toInt() ?? 0,
      unwanted: (json['unwanted'] as num?)?.toInt() ?? 0,
      other: (json['other'] as num?)?.toInt() ?? 0,
      cleanable: (json['cleanable'] as num?)?.toInt() ?? 0,
      totalSizeBytes: (json['totalSizeBytes'] as num?)?.toInt() ?? 0,
      cleanableSizeBytes: (json['cleanableSizeBytes'] as num?)?.toInt() ?? 0,
      senderCount: (json['senderCount'] as num?)?.toInt() ?? 0,
    );
  }

  final int total;
  final int marketing;
  final int newsletter;
  final int social;
  final int unwanted;
  final int other;
  final int cleanable;
  final int totalSizeBytes;
  final int cleanableSizeBytes;
  final int senderCount;

  int countFor(EmailCategory category) {
    switch (category) {
      case EmailCategory.all:
        return total;
      case EmailCategory.marketing:
        return marketing;
      case EmailCategory.newsletter:
        return newsletter;
      case EmailCategory.social:
        return social;
      case EmailCategory.unwanted:
        return unwanted;
      case EmailCategory.other:
        return other;
    }
  }
}

class SenderGroup {
  const SenderGroup({
    required this.senderEmail,
    required this.senderName,
    required this.domain,
    required this.category,
    required this.count,
    required this.unreadCount,
    required this.totalSizeBytes,
    required this.latestDate,
    required this.unsubscribeHttpUrl,
    required this.unsubscribeMailto,
    required this.uids,
    required this.sampleSubjects,
  });

  factory SenderGroup.fromJson(Map<String, dynamic> json) {
    final unsub = json['unsubscribe'] as Map<String, dynamic>? ?? {};
    final rawUids = json['uids'] as List<dynamic>? ?? const [];
    final rawSubjects = json['sampleSubjects'] as List<dynamic>? ?? const [];

    return SenderGroup(
      senderEmail: json['senderEmail'] as String? ?? '',
      senderName: json['senderName'] as String? ?? '',
      domain: json['domain'] as String? ?? '',
      category: EmailCategory.fromApi(json['category'] as String?),
      count: (json['count'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      totalSizeBytes: (json['totalSizeBytes'] as num?)?.toInt() ?? 0,
      latestDate: json['latestDate'] as String?,
      unsubscribeHttpUrl: unsub['httpUrl'] as String?,
      unsubscribeMailto: unsub['mailto'] as String?,
      uids: rawUids.map((e) => (e as num).toInt()).toList(),
      sampleSubjects: rawSubjects.map((e) => e.toString()).toList(),
    );
  }

  final String senderEmail;
  final String senderName;
  final String domain;
  final EmailCategory category;
  final int count;
  final int unreadCount;
  final int totalSizeBytes;
  final String? latestDate;
  final String? unsubscribeHttpUrl;
  final String? unsubscribeMailto;
  final List<int> uids;
  final List<String> sampleSubjects;

  bool get hasUnsubscribe =>
      (unsubscribeHttpUrl != null && unsubscribeHttpUrl!.isNotEmpty) ||
      (unsubscribeMailto != null && unsubscribeMailto!.isNotEmpty);
}

class ScanResult {
  const ScanResult({
    required this.accountEmail,
    required this.providerName,
    required this.isDemo,
    required this.folder,
    required this.summary,
    required this.senders,
  });

  factory ScanResult.fromJson(Map<String, dynamic> json) {
    final account = json['account'] as Map<String, dynamic>? ?? {};
    final rawSenders = json['senders'] as List<dynamic>? ?? const [];

    return ScanResult(
      accountEmail: account['email'] as String? ?? '',
      providerName: account['providerName'] as String? ?? '',
      isDemo: account['isDemo'] as bool? ?? false,
      folder: json['folder'] as String? ?? 'INBOX',
      summary: InboxSummary.fromJson(json['summary'] as Map<String, dynamic>? ?? {}),
      senders: rawSenders
          .map((e) => SenderGroup.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final String accountEmail;
  final String providerName;
  final bool isDemo;
  final String folder;
  final InboxSummary summary;
  final List<SenderGroup> senders;
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

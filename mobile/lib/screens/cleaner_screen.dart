import 'package:flutter/material.dart';

import '../models/email_models.dart';
import '../services/api_client.dart';
import 'connect_screen.dart';

enum SenderSort { count, size, latest }

class CleanerScreen extends StatefulWidget {
  const CleanerScreen({
    super.key,
    required this.api,
    required this.initialScan,
  });

  final ApiClient api;
  final ScanResult initialScan;

  @override
  State<CleanerScreen> createState() => _CleanerScreenState();
}

class _CleanerScreenState extends State<CleanerScreen> {
  late ScanResult _scan;
  EmailCategory _selectedCategory = EmailCategory.all;
  SenderSort _sort = SenderSort.count;
  String _searchQuery = '';
  final Set<String> _selectedSenders = {};
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _scan = widget.initialScan;
  }

  List<SenderGroup> get _visibleSenders {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = _scan.senders.where((s) {
      if (_selectedCategory != EmailCategory.all && s.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        return s.senderName.toLowerCase().contains(query) ||
            s.senderEmail.toLowerCase().contains(query) ||
            s.domain.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sort) {
        case SenderSort.count:
          return b.count.compareTo(a.count);
        case SenderSort.size:
          return b.totalSizeBytes.compareTo(a.totalSizeBytes);
        case SenderSort.latest:
          return (b.latestDate ?? '').compareTo(a.latestDate ?? '');
      }
    });
    return filtered;
  }

  int get _selectedEmailCount {
    return _scan.senders
        .where((s) => _selectedSenders.contains(s.senderEmail))
        .fold<int>(0, (sum, s) => sum + s.count);
  }

  Future<void> _refresh() async {
    setState(() => _isBusy = true);
    try {
      final updated = await widget.api.scanInbox();
      if (!mounted) return;
      setState(() {
        _scan = updated;
        _selectedSenders.removeWhere(
          (email) => !updated.senders.any((s) => s.senderEmail == email),
        );
      });
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _runBulkAction(
    String action,
    List<String> senderEmails, {
    bool confirmTrash = true,
  }) async {
    if (senderEmails.isEmpty) return;

    final targetCount = _scan.senders
        .where((s) => senderEmails.contains(s.senderEmail))
        .fold<int>(0, (sum, s) => sum + s.count);

    if (action == 'trash' && confirmTrash) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Move emails to Trash?'),
          content: Text(
            'This will move $targetCount email(s) from ${senderEmails.length} sender(s) to Trash.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Move to Trash'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _isBusy = true);
    try {
      final affected = await widget.api.bulkAction(
        action: action,
        senderEmails: senderEmails,
      );
      final updated = await widget.api.scanInbox();
      if (!mounted) return;
      setState(() {
        _scan = updated;
        _selectedSenders.removeAll(senderEmails);
      });
      final verb = action == 'trash'
          ? 'Moved to Trash'
          : action == 'archive'
              ? 'Archived'
              : 'Marked as read';
      _showSnack('$verb: $affected email(s)');
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _quickCleanMarketingAndUnwanted() async {
    final targets = _scan.senders
        .where(
          (s) =>
              s.category == EmailCategory.marketing ||
              s.category == EmailCategory.unwanted,
        )
        .map((s) => s.senderEmail)
        .toList();

    if (targets.isEmpty) {
      _showSnack('No marketing or unwanted emails left to clean!');
      return;
    }
    await _runBulkAction('trash', targets);
  }

  Future<void> _unsubscribeSender(SenderGroup sender) async {
    setState(() => _isBusy = true);
    try {
      final res = await widget.api.unsubscribe(sender.senderEmail);
      _showSnack(res['message'] as String? ?? 'Unsubscribe processed');
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _disconnect() async {
    await widget.api.disconnect();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ConnectScreen(api: widget.api)),
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  void _showSenderDetails(SenderGroup sender) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sender.senderName,
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                '${sender.senderEmail} · ${sender.count} emails (${formatBytes(sender.totalSizeBytes)})',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Text(
                'Recent Subjects',
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              ...sender.sampleSubjects.map(
                (subj) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.email_outlined, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          subj,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(ctx).colorScheme.error,
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _runBulkAction('trash', [sender.senderEmail]);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text('Trash All (${sender.count})'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _runBulkAction('archive', [sender.senderEmail]);
                    },
                    icon: const Icon(Icons.archive_outlined),
                    label: const Text('Archive'),
                  ),
                  if (sender.hasUnsubscribe)
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _unsubscribeSender(sender);
                      },
                      icon: const Icon(Icons.unsubscribe_outlined),
                      label: const Text('Unsubscribe'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visible = _visibleSenders;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'InboxSweep',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              '${_scan.accountEmail}${_scan.isDemo ? ' · Demo' : ''}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          PopupMenuButton<SenderSort>(
            tooltip: 'Sort senders',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (_) => const [
              PopupMenuItem(value: SenderSort.count, child: Text('Most Emails')),
              PopupMenuItem(value: SenderSort.size, child: Text('Largest Size')),
              PopupMenuItem(value: SenderSort.latest, child: Text('Most Recent')),
            ],
          ),
          IconButton(
            tooltip: 'Rescan Inbox',
            onPressed: _isBusy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Switch Account',
            onPressed: _isBusy ? null : _disconnect,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isBusy) const LinearProgressIndicator(minHeight: 3),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.primaryContainer.withOpacity(0.55),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_scan.summary.cleanable} cleanable emails',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatBytes(_scan.summary.cleanableSizeBytes)} across ${_scan.summary.senderCount} senders (${_scan.summary.total} scanned)',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _isBusy ? null : _quickCleanMarketingAndUnwanted,
                    icon: const Icon(Icons.auto_delete_rounded, size: 18),
                    label: const Text('Quick Clean'),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: EmailCategory.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = EmailCategory.values[index];
                final count = _scan.summary.countFor(cat);
                final selected = _selectedCategory == cat;
                return FilterChip(
                  selected: selected,
                  label: Text('${cat.label} ($count)'),
                  avatar: Icon(cat.icon, size: 16, color: cat.color),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'Search sender name or domain...',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.mark_email_read_outlined,
                          size: 56,
                          color: colors.primary.withOpacity(0.6),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No senders in this view',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final sender = visible[index];
                        final isSelected = _selectedSenders.contains(sender.senderEmail);
                        final cat = sender.category;
                        final initial = sender.senderName.isNotEmpty
                            ? sender.senderName[0].toUpperCase()
                            : '?';

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isSelected
                                  ? colors.primary
                                  : colors.outlineVariant.withOpacity(0.6),
                              width: isSelected ? 1.6 : 1,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _showSenderDetails(sender),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: isSelected,
                                    onChanged: (checked) {
                                      setState(() {
                                        if (checked == true) {
                                          _selectedSenders.add(sender.senderEmail);
                                        } else {
                                          _selectedSenders.remove(sender.senderEmail);
                                        }
                                      });
                                    },
                                  ),
                                  CircleAvatar(
                                    backgroundColor: cat.color.withOpacity(0.14),
                                    child: Text(
                                      initial,
                                      style: TextStyle(
                                        color: cat.color,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                sender.senderName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme.textTheme.titleSmall?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: cat.color.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '${sender.count}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: cat.color,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${sender.senderEmail} · ${formatBytes(sender.totalSizeBytes)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        if (sender.sampleSubjects.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            sender.sampleSubjects.first,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Trash all from sender',
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: colors.error,
                                    ),
                                    onPressed: _isBusy
                                        ? null
                                        : () => _runBulkAction('trash', [sender.senderEmail]),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _selectedSenders.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(top: BorderSide(color: colors.outlineVariant)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_selectedSenders.length} sender(s) · $_selectedEmailCount emails',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          children: [
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _selectedSenders.addAll(
                                    visible.map((s) => s.senderEmail),
                                  );
                                });
                              },
                              child: const Text('Select Visible'),
                            ),
                            TextButton(
                              onPressed: () => setState(_selectedSenders.clear),
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isBusy
                                ? null
                                : () => _runBulkAction(
                                      'mark_read',
                                      _selectedSenders.toList(),
                                    ),
                            icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                            label: const Text('Read'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isBusy
                                ? null
                                : () => _runBulkAction(
                                      'archive',
                                      _selectedSenders.toList(),
                                    ),
                            icon: const Icon(Icons.archive_outlined, size: 18),
                            label: const Text('Archive'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.error,
                            ),
                            onPressed: _isBusy
                                ? null
                                : () => _runBulkAction(
                                      'trash',
                                      _selectedSenders.toList(),
                                    ),
                            icon: const Icon(Icons.delete_rounded, size: 18),
                            label: const Text('Trash'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

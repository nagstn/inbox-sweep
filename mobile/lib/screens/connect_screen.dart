import 'dart:async';

import 'package:flutter/material.dart';

import '../models/email_models.dart';
import '../services/api_client.dart';
import 'cleaner_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _hostCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '993');
  late final TextEditingController _serverUrlCtrl;

  bool _obscurePassword = true;
  bool _useTls = true;
  bool _allowSelfSigned = false;
  bool _showAdvanced = false;
  bool _isLoading = false;
  ProviderDetection? _detected;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _serverUrlCtrl = TextEditingController(text: widget.api.baseUrl);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _serverUrlCtrl.dispose();
    super.dispose();
  }

  void _onEmailChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (!trimmed.contains('@') || !trimmed.split('@').last.contains('.')) {
      setState(() => _detected = null);
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () async {
      widget.api.baseUrl = _serverUrlCtrl.text.trim();
      try {
        final info = await widget.api.detectProvider(trimmed);
        if (!mounted) return;
        setState(() {
          _detected = info;
          _hostCtrl.text = info.host;
          _portCtrl.text = info.port.toString();
          _useTls = info.secure;
        });
      } catch (_) {
        // Ignore silent auto-detect errors while typing
      }
    });
  }

  Future<void> _connect({bool demo = false}) async {
    if (!demo && !(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      widget.api.baseUrl = _serverUrlCtrl.text.trim();
      await widget.api.connect(
        email: _emailCtrl.text.trim().isEmpty
            ? 'demo.user@gmail.com'
            : _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
        host: _hostCtrl.text.trim(),
        port: int.tryParse(_portCtrl.text.trim()) ?? 993,
        secure: _useTls,
        allowSelfSigned: _allowSelfSigned,
        demo: demo,
      );

      final scanResult = await widget.api.scanInbox();
      if (!mounted) return;

      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => CleanerScreen(
            api: widget.api,
            initialScan: scanResult,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [colors.primary, colors.tertiary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.cleaning_services_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'InboxSweep',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Connect any email ID (Gmail, Outlook, Yahoo, iCloud, or custom domain) to group senders and bulk-clean marketing & unwanted mail.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withOpacity(0.92),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      onChanged: _onEmailChanged,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        hintText: 'you@gmail.com, name@company.com...',
                        prefixIcon: Icon(Icons.alternate_email_rounded),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (s.isEmpty || !s.contains('@') || !s.contains('.')) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    if (_detected != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.primary.withOpacity(0.25),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              _detected!.detected
                                  ? Icons.verified_rounded
                                  : Icons.dns_rounded,
                              size: 20,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_detected!.name} (${_detected!.host}:${_detected!.port})',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _detected!.authHint,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password / App Password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(() => _obscurePassword = !_obscurePassword);
                          },
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) {
                          return 'Enter your password or App Password';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                        child: Row(
                          children: [
                            Icon(
                              _showAdvanced
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Advanced IMAP & Server Settings',
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_showAdvanced) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _hostCtrl,
                              decoration: const InputDecoration(
                                labelText: 'IMAP Host',
                                hintText: 'imap.gmail.com',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 1,
                            child: TextFormField(
                              controller: _portCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Port',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Use SSL / TLS'),
                        value: _useTls,
                        onChanged: (v) => setState(() => _useTls = v),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Trust Local / Self-Signed TLS Certs'),
                        subtitle: const Text(
                          'Enable if antivirus or proxy causes certificate errors',
                        ),
                        value: _allowSelfSigned,
                        onChanged: (v) => setState(() => _allowSelfSigned = v),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _serverUrlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Backend Server URL',
                          hintText: 'http://10.0.2.2:3001',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(color: colors.onErrorContainer),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _isLoading ? null : () => _connect(demo: false),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      icon: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login_rounded),
                      label: Text(
                        _isLoading ? 'Connecting & Scanning...' : 'Connect & Scan Inbox',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _isLoading ? null : () => _connect(demo: true),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      label: const Text('Try Demo Inbox (No Login Needed)'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

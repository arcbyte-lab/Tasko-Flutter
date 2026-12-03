import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../tasks/http_tasks_api.dart' show ApiException;

/// Where a user who must change their password stays until they do (v2-B6).
/// A plain stand-in: v2-B7 draws `account ! change-password-page`.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({
    super.key,
    required this.onChange,
    required this.onLogOut,
  });

  /// Throws the server's refusal, shown under the fields.
  final Future<void> Function(String current, String newPassword) onChange;
  final VoidCallback onLogOut;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onChange(_current.text, _new.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = "Can't reach the server");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Change your password',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: c.textStrong,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose a new password before you go on.',
              style: TextStyle(fontSize: 15, color: c.textMuted),
            ),
            const SizedBox(height: 24),
            TextField(
              key: const Key('current-password'),
              controller: _current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('new-password'),
              controller: _new,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New password (8 or more characters)',
              ),
            ),
            if (_error case final e?) ...[
              const SizedBox(height: 12),
              Text(e, style: TextStyle(fontSize: 14, color: c.tintRedText)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Save new password'),
            ),
            TextButton(
              onPressed: widget.onLogOut,
              child: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}

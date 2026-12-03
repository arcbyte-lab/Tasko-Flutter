import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart' show fontFamily;
import '../tasks/http_tasks_api.dart' show ApiException;
import '../widgets/back_pill.dart';
import '../widgets/labeled_field.dart';

/// Shortest new password; the server checks it too (v2-A4).
const minPassword = 8;

/// Change password (v2-B7), frame `account ! change-password-page`.
///
/// From Account, as drawn: the back pill and Cancel go back. [forced] is the
/// login gate's version (v2-B6), which the frames don't draw: the user may
/// not leave until the password is changed, so there is no way back, only
/// Log out (owner, 2026-12-03).
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({
    super.key,
    required this.onChange,
    this.forced = false,
    this.onBack,
    this.onLogOut,
  }) : assert(forced ? onLogOut != null : onBack != null);

  /// Throws the server's refusal, shown under the fields.
  final Future<void> Function(String current, String newPassword) onChange;
  final bool forced;

  /// From Account: back, after Cancel or a change.
  final VoidCallback? onBack;

  /// Forced: the only other way out.
  final VoidCallback? onLogOut;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _valid =>
      _current.text.isNotEmpty &&
      _new.text.length >= minPassword &&
      _confirm.text == _new.text;

  /// A mismatch, once the confirm field has something in it. Length is the
  /// hint's job.
  String? get _problem => _confirm.text.isNotEmpty && _confirm.text != _new.text
      ? "The new passwords don't match."
      : null;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onChange(_current.text, _new.text);
      if (!widget.forced) widget.onBack!();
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
    void changed(String _) => setState(() => _error = null);
    final error = _error ?? _problem;

    final update = FilledButton(
      onPressed: _busy || !_valid ? null : _save,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        shape: const StadiumBorder(),
        backgroundColor: c.actionPrimary,
        foregroundColor: c.textOnColor,
        disabledBackgroundColor: c.actionPrimaryDisabled,
        disabledForegroundColor: c.textOnColor,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: const Text('Update password'),
    );

    return Scaffold(
      backgroundColor: c.surfaceBase,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(15, 12, 15, 24),
                children: [
                  if (!widget.forced)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: BackPill(widget.onBack!, label: 'MY ACCOUNT'),
                    ),
                  SizedBox(height: widget.forced ? 40 : 28),
                  Text(
                    'Change password',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w500,
                      color: c.textStrong,
                    ),
                  ),
                  if (widget.forced) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Choose a new password before you go on.',
                      style: TextStyle(fontSize: 15, color: c.textMuted),
                    ),
                  ],
                  const SizedBox(height: 32),
                  LabeledField(
                    label: 'CURRENT PASSWORD',
                    fieldKey: const Key('current-password'),
                    controller: _current,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.next,
                    onChanged: changed,
                  ),
                  const SizedBox(height: 20),
                  LabeledField(
                    label: 'NEW PASSWORD',
                    fieldKey: const Key('new-password'),
                    controller: _new,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    hint: 'At least $minPassword characters.',
                    onChanged: changed,
                  ),
                  const SizedBox(height: 20),
                  LabeledField(
                    label: 'CONFIRM NEW PASSWORD',
                    fieldKey: const Key('confirm-password'),
                    controller: _confirm,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onChanged: changed,
                    onSubmitted: (_) => _valid && !_busy ? _save() : null,
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error,
                      style: TextStyle(fontSize: 13, color: c.tintRedText),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 8, 15, 12),
              child: widget.forced
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        update,
                        TextButton(
                          onPressed: widget.onLogOut,
                          child: Text(
                            'Log out',
                            style: TextStyle(color: c.textMuted),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: widget.onBack,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              shape: const StadiumBorder(),
                              backgroundColor: c.surfaceRaised,
                              foregroundColor: c.textStrong,
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        Expanded(child: update),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

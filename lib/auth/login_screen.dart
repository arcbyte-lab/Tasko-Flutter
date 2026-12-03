import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart' show fontFamily;
import '../tasks/http_tasks_api.dart';
import '../tasks/models.dart';

/// Login v2 (B33), frame `auth ! login`. [onLogin] gets the token and the
/// user once the
/// server accepts the email and password.
///
/// The frame asks for a NIK; the server and decision 0031 log in by email,
/// so the field says EMAIL.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onLogin, this.logIn = login});

  final void Function(String token, User user) onLogin;

  /// The server call; tests pass a fake.
  final Future<(String, User)> Function(String email, String password) logIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (token, user) = await widget.logIn(
        _email.text.trim(),
        _password.text,
      );
      widget.onLogin(token, user);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = "Can't reach the server");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    // Status bar icons that read on surface/base, in either theme.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: c.surfaceBase,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 24),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Tasko',
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w500,
                        color: c.textStrong,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Log in with your email and password.',
                      style: TextStyle(fontSize: 15, color: c.textMuted),
                    ),
                    const SizedBox(height: 32),
                    _Field(
                      label: 'EMAIL',
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 20),
                    _Field(
                      label: 'PASSWORD',
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _busy ? null : _submit(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(fontSize: 13, color: c.tintRedText),
                      ),
                    ],
                    const SizedBox(height: 32),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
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
                      child: const Text('Log in'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Forgot your password? Ask your admin to reset it.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: c.textSubtle),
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

/// A label over a rounded field, as `field-group` in the frame.
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.obscureText = false,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: c.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          obscureText: obscureText,
          onSubmitted: onSubmitted,
          cursorColor: c.actionPrimary,
          style: TextStyle(fontSize: 15, color: c.textStrong),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: c.surfaceRaised,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 11.5,
            ),
            enabledBorder: border(c.borderDefault),
            focusedBorder: border(c.actionPrimary),
          ),
        ),
      ],
    );
  }
}

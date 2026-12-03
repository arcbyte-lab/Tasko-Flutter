import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// A label over a rounded field, as `field-group` in the frames (login,
/// change password), with an optional [hint] under it (v2-B7).
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.obscureText = false,
    this.onSubmitted,
    this.onChanged,
    this.hint,
    this.error,
    this.fieldKey,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  /// A line under the field: "At least 8 characters."
  final String? hint;

  /// A refusal for this field ("That email is already in use"), in red; it
  /// takes the hint's place.
  final String? error;

  /// The text field's own key, for tests.
  final Key? fieldKey;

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
          key: fieldKey,
          controller: controller,
          onChanged: onChanged,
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
        if (error case final e?) ...[
          const SizedBox(height: 6),
          Text(e, style: TextStyle(fontSize: 12, color: c.tintRedText)),
        ] else if (hint case final h?) ...[
          const SizedBox(height: 6),
          Text(h, style: TextStyle(fontSize: 12, color: c.textSubtle)),
        ],
      ],
    );
  }
}

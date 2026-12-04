import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'pickers.dart';

/// "reject": a required reason. Resolves to it, or null when dismissed.
Future<String?> showRejectSheet(BuildContext context) =>
    showPicker<String>(context, const V1Screen(_RejectSheet()));

/// "submit proof": a required http(s) link (arcbyte decision 0007). Resolves
/// to it, or null when dismissed.
/// [field] names what to paste: "link", or until uploads (v2-B24) "link to
/// the image" for an Image task.
Future<String?> showProofSheet(BuildContext context, {String field = 'link'}) =>
    showPicker<String>(context, V1Screen(_ProofSheet(field)));

class _RejectSheet extends StatefulWidget {
  const _RejectSheet();

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  String _reason = '';

  @override
  Widget build(BuildContext context) => _ReasonFrame(
    title: 'reject',
    button: 'reject',
    destructive: true,
    onReason: (v) => setState(() => _reason = v),
    onSubmit: _reason.trim().isEmpty
        ? null
        : () => Navigator.pop(context, _reason.trim()),
  );
}

class _ProofSheet extends StatefulWidget {
  const _ProofSheet(this.field);

  final String field;

  @override
  State<_ProofSheet> createState() => _ProofSheetState();
}

class _ProofSheetState extends State<_ProofSheet> {
  String _link = '';

  bool get _valid {
    final uri = Uri.tryParse(_link.trim());
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) => _ReasonFrame(
    title: 'submit proof',
    button: 'send for review',
    field: widget.field,
    lines: 1,
    destructive: false,
    onReason: (v) => setState(() => _link = v),
    onSubmit: _valid ? () => Navigator.pop(context, _link.trim()) : null,
  );
}

/// Title, a required [field] ("reason"), then one full-width
/// button.
class _ReasonFrame extends StatelessWidget {
  const _ReasonFrame({
    required this.title,
    required this.button,
    required this.destructive,
    required this.onReason,
    required this.onSubmit,
    this.field = 'reason',
    this.lines = 3,
  });

  final String title;
  final String button;
  final String field;
  final int lines;
  final bool destructive;
  final ValueChanged<String> onReason;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: V1Colors.border),
    );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                text: '$field ',
                children: const [
                  TextSpan(
                    text: 'required',
                    style: TextStyle(color: V1Colors.destructive),
                  ),
                ],
              ),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: V1Colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              autofocus: true,
              onChanged: onReason,
              minLines: lines,
              maxLines: lines == 1 ? 1 : 5,
              keyboardType: lines == 1 ? TextInputType.url : null,
              style: const TextStyle(fontSize: 15),
              decoration: InputDecoration(
                border: border,
                enabledBorder: border,
                isDense: true,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onSubmit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                backgroundColor: destructive ? V1Colors.destructive : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              child: Text(button),
            ),
          ],
        ),
      ),
    );
  }
}

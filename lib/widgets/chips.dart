import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// A detail page meta chip (`chip ! assignee`, `chip ! proof`): an outlined
/// pill with a leading avatar or icon (v2-B5).
class MetaChip extends StatelessWidget {
  const MetaChip({
    super.key,
    required this.leading,
    required this.label,
    this.color,
  });

  final Widget leading;
  final String label;

  /// The label's colour; strong text by default.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      height: 32,
      padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
      decoration: BoxDecoration(
        border: Border.all(color: c.borderDefault),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          SizedBox(width: 24, child: Center(child: leading)),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: color ?? c.textStrong),
            ),
          ),
        ],
      ),
    );
  }
}

/// A rounded chip with an icon and a label. The new-project sheet's, until
/// phase 5 (B53) restyles it.
class SheetChip extends StatelessWidget {
  const SheetChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: c.surfaceRaised,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: iconColor ?? c.textMuted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: c.textDefault,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

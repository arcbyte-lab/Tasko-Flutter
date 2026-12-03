import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The `button ! previous` pill: "‹ MY ACCOUNT".
class BackPill extends StatelessWidget {
  const BackPill(this.onTap, {super.key, this.label = 'MY ACCOUNT'});

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: c.surfaceRaised,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 28,
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chevron_left, size: 24, color: c.iconDefault),
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: c.textStrong),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

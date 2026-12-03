import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// One grey block of a loading skeleton (v2-B5). [width] null fills the row.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height});

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.of(context).surfaceRaised,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

/// A failed load (v2-B5): what failed, in a red banner, and Retry.
class RetryBanner extends StatelessWidget {
  const RetryBanner({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(15, 8, 15, 0),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: c.tintRedBg,
        border: Border.all(color: c.tintRedBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 14, color: c.tintRedText),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// A raised round icon button (v2-B5): the top bars' actions. [size] is
/// 36×36 (a circle, task detail) or 36×28 (a pill, home). A null [onTap]
/// greys it out.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.tooltip,
    required this.onTap,
    this.icon,
    this.child,
    this.size = const Size(36, 36),
  }) : assert(icon != null || child != null);

  final String tooltip;
  final VoidCallback? onTap;
  final IconData? icon;

  /// Drawn instead of [icon] (a badge over the bell, the create ring).
  final Widget? child;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.surfaceRaised,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.fromSize(
            size: size,
            child: Center(
              child:
                  child ??
                  Icon(
                    icon,
                    size: 18,
                    color: onTap == null ? c.textDisabled : c.iconDefault,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

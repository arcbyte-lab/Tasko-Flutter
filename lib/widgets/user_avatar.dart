import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../tasks/models.dart';

/// How someone else's avatar is filled. The viewer's is always solid blue.
enum AvatarTone {
  /// Task rows and detail chips: a slate tint.
  slate,

  /// Member pickers: a blue tint.
  blue,

  /// Discussion: one of the frame's fills, picked by user id, white text.
  colorful,
}

/// A person's initial in a circle (v2-B5): the viewer's is solid blue,
/// anyone else's follows [tone], and nobody's is a raised disc with a person
/// icon.
class UserAvatar extends StatelessWidget {
  const UserAvatar(
    this.user, {
    super.key,
    this.mine = false,
    this.size = 24,
    this.tone = AvatarTone.slate,
    this.label,
  });

  final User? user;
  final bool mine;
  final double size;
  final AvatarTone tone;

  /// The text the initial comes from, when it isn't the name ("Me").
  final String? label;

  // The discussion frame's fills; they sit under white text in both themes.
  static const _fills = [
    Color(0xFF059669),
    Color(0xFF7C3AED),
    Color(0xFFD97706),
    Color(0xFFDB2777),
    Color(0xFF0891B2),
  ];

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final u = user;
    final (Color fill, Color text) = mine
        ? (c.actionPrimary, c.textOnColor)
        : switch (tone) {
            AvatarTone.slate => (c.tintSlateBg, c.tintSlateText),
            AvatarTone.blue => (c.tintBlueBg, c.tintBlueText),
            AvatarTone.colorful when u != null => (
              _fills[u.id % _fills.length],
              Colors.white,
            ),
            AvatarTone.colorful => (c.surfaceRaised, c.textMuted),
          };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: u == null ? c.surfaceRaised : fill,
      ),
      child: u == null
          ? Icon(Icons.person_outline, size: size * 0.58, color: c.textMuted)
          : Text(
              (label ?? u.name).characters.first.toUpperCase(),
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w600,
                color: text,
              ),
            ),
    );
  }
}

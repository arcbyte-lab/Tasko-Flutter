import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../widgets/user_avatar.dart' show photoCircle;

/// The five tabs of the v2 app, in nav-bar order.
enum NavTab { recurring, media, home, discussion, account }

/// The `nav-bar` component of Frames v.2 (B32): five items on surface/pure,
/// the open tab in action/primary. The account item is the viewer's initial;
/// it fills with action/primary while Account is open.
class NavBar extends StatelessWidget {
  const NavBar({
    super.key,
    required this.active,
    required this.initial,
    required this.onSelect,
    this.unreadChats = false,
    this.photo,
  });

  final NavTab active;

  /// A dot on the Discussion icon while a thread has something unread
  /// (owner, 2026-12-04).
  final bool unreadChats;

  /// The viewer's initial, on the avatar.
  final String initial;

  /// The viewer's photo (v2-B13), shown in place of the initial.
  final String? photo;
  final ValueChanged<NavTab> onSelect;

  static const _icons = {
    NavTab.recurring: Icons.repeat,
    NavTab.media: Icons.view_in_ar_outlined,
    NavTab.home: Icons.home_outlined,
    NavTab.discussion: Icons.forum_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    Widget item(NavTab tab) {
      final on = tab == active;
      final icon = _icons[tab];
      return Semantics(
        selected: on,
        child: InkResponse(
          onTap: () => onSelect(tab),
          radius: 22,
          child: Tooltip(
            message: tab.label,
            child: SizedBox.square(
              dimension: 39,
              child: Center(
                child: icon != null
                    ? Badge(
                        key: tab == NavTab.discussion
                            ? const Key('nav-unread-dot')
                            : null,
                        isLabelVisible: tab == NavTab.discussion && unreadChats,
                        smallSize: 8,
                        backgroundColor: c.actionDanger,
                        child: Icon(
                          icon,
                          size: 24,
                          color: on ? c.actionPrimary : c.iconDefault,
                        ),
                      )
                    : _Avatar(initial, photo: photo, on: on),
              ),
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: c.surfacePure,
      child: SafeArea(
        top: false,
        child: Padding(
          // The frame's 4 / 15 padding, less the touch target's margin.
          padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final tab in NavTab.values) item(tab)],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.initial, {this.photo, required this.on});

  final String initial;
  final String? photo;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final circle = CircleAvatar(
      radius: 10,
      backgroundColor: on ? c.actionPrimary : c.iconDefault,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: on ? c.textOnColor : c.surfacePure,
        ),
      ),
    );
    if (photo == null) return circle;
    // The open tab rings the photo in action/primary, as it fills the initial.
    return Container(
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? c.actionPrimary : Colors.transparent,
      ),
      child: photoCircle(photo!, 20, circle),
    );
  }
}

extension NavTabLabel on NavTab {
  String get label => switch (this) {
    NavTab.recurring => 'Recurring',
    NavTab.media => 'Media',
    NavTab.home => 'Home',
    NavTab.discussion => 'Discussion',
    NavTab.account => 'Account',
  };
}

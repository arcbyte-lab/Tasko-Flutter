import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../account/account_tab.dart';
import '../core/theme/app_colors.dart';
import '../tasks/home_cubit.dart';
import '../tasks/screens/discussion_screen.dart';
import '../tasks/screens/home_panel.dart';
import '../tasks/screens/media_screen.dart';
import 'nav_bar.dart';

/// The v2 app shell (B32): one page per tab under the nav bar. Home opens
/// first. Only the open tab is built, so Discussion reloads each time it
/// opens; Home's state lives in [HomeCubit], above the shell.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.onLogOut});

  final VoidCallback onLogOut;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  // UI state: the open tab.
  var _tab = NavTab.home;

  @override
  Widget build(BuildContext context) {
    final user = context.select((HomeCubit c) => c.state.user);
    final tabs = context.select((HomeCubit c) => c.state.tabs);
    final unreadChats = context.select(
      (HomeCubit c) => c.state.chatsUnread > 0,
    );
    return Scaffold(
      body: switch (_tab) {
        NavTab.home => const HomePanel(),
        NavTab.discussion => const DiscussionTab(),
        NavTab.media => const MediaTab(),
        NavTab.account => AccountTab(
          onLogOut: widget.onLogOut,
          user: user,
          tabs: tabs,
        ),
        // Built in its own phase: Recurring (6).
        final tab => _NotYet(tab),
      },
      bottomNavigationBar: NavBar(
        active: _tab,
        initial: user?.name.characters.firstOrNull?.toUpperCase() ?? '',
        unreadChats: unreadChats,
        onSelect: (tab) => setState(() => _tab = tab),
      ),
    );
  }
}

class _NotYet extends StatelessWidget {
  const _NotYet(this.tab);

  final NavTab tab;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ColoredBox(
      color: c.surfaceBase,
      child: Center(
        child: Text(
          '${tab.label} is not built yet',
          style: TextStyle(fontSize: 15, color: c.textMuted),
        ),
      ),
    );
  }
}

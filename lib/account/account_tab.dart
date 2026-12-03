import 'package:flutter/material.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/theme/app_colors.dart';
import '../core/toast.dart';
import '../tasks/tasks_api.dart';
import 'appearance_page.dart';
import 'change_password_page.dart';

/// The Account tab. Phase 7 (B64) builds the account page; until then it is
/// a plain entry row to Appearance (B34) and a Log out row, the one way out
/// since home lost its account menu (B41). The open page is UI state; the nav
/// bar stays below both, as drawn.
class AccountTab extends StatefulWidget {
  const AccountTab({super.key, required this.onLogOut});

  final VoidCallback onLogOut;

  @override
  State<AccountTab> createState() => _AccountTabState();
}

enum _Page { appearance, password }

class _AccountTabState extends State<AccountTab> {
  _Page? _page;

  @override
  Widget build(BuildContext context) {
    if (_page case final page?) {
      void back() => setState(() => _page = null);
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (_, _) => back(),
        child: switch (page) {
          _Page.appearance => AppearancePage(onBack: back),
          _Page.password => ChangePasswordPage(
            onChange: (current, next) async {
              await context.read<TasksApi>().changePassword(current, next);
              if (context.mounted) showToast(context, 'Password updated');
            },
            onBack: back,
          ),
        },
      );
    }
    final c = AppColors.of(context);
    return ColoredBox(
      color: c.surfaceBase,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(15, 68, 15, 24),
          children: [
            Material(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                title: Text(
                  'Appearance',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: c.textStrong,
                  ),
                ),
                trailing: Icon(Icons.chevron_right, color: c.iconDefault),
                onTap: () => setState(() => _page = _Page.appearance),
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                title: Text(
                  'Change password',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: c.textStrong,
                  ),
                ),
                trailing: Icon(Icons.chevron_right, color: c.iconDefault),
                onTap: () => setState(() => _page = _Page.password),
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                title: Text(
                  'Log out',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: c.actionDanger,
                  ),
                ),
                onTap: widget.onLogOut,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

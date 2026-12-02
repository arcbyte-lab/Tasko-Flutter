import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import 'appearance_page.dart';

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

class _AccountTabState extends State<AccountTab> {
  var _appearance = false;

  @override
  Widget build(BuildContext context) {
    if (_appearance) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (_, _) => setState(() => _appearance = false),
        child: AppearancePage(
          onBack: () => setState(() => _appearance = false),
        ),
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
                onTap: () => setState(() => _appearance = true),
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

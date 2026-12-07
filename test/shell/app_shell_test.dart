import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_colors.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/core/theme/appearance_cubit.dart';
import 'package:tasko/shell/app_shell.dart';
import 'package:tasko/shell/nav_bar.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/screens/discussion_screen.dart';
import 'package:tasko/tasks/screens/home_panel.dart';
import 'package:tasko/tasks/screens/media_screen.dart';
import 'package:tasko/tasks/screens/recurring_screen.dart';
import 'package:tasko/tasks/tasks_api.dart';

void main() {
  final now = DateTime(2026, 10, 7, 10);

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeTasksApi(today: now);
    await tester.pumpWidget(
      // As main.dart: Appearance's choice is read app-wide.
      BlocProvider(
        create: (_) => AppearanceCubit(),
        child: MaterialApp(
          theme: darkTheme,
          home: RepositoryProvider<TasksApi>.value(
            value: api,
            child: BlocProvider(
              create: (_) => HomeCubit(api, now: () => now)..load(),
              child: AppShell(onLogOut: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Color iconColor(WidgetTester tester, IconData icon) => tester
      .widget<Icon>(
        find.descendant(of: find.byType(NavBar), matching: find.byIcon(icon)),
      )
      .color!;

  testWidgets('home opens first, its icon in action/primary', (tester) async {
    await pump(tester);
    expect(find.byType(HomePanel), findsOneWidget);
    expect(
      iconColor(tester, Icons.home_outlined),
      AppColors.dark.actionPrimary,
    );
    expect(iconColor(tester, Icons.repeat), AppColors.dark.iconDefault);
  });

  testWidgets('each item opens its tab', (tester) async {
    await pump(tester);
    for (final (tip, shows) in [
      ('Recurring', find.byType(RecurringTab)),
      ('Media', find.byType(MediaTab)),
      ('Discussion', find.byType(DiscussionListView)),
      ('Account', find.text('Appearance')),
      ('Home', find.byType(HomePanel)),
    ]) {
      // the nav bar's; home's top bar has an Account menu too
      await tester.tap(find.byTooltip(tip).last);
      await tester.pumpAndSettle();
      expect(shows, findsOneWidget, reason: tip);
    }
  });

  testWidgets('the avatar fills blue while Account is open', (tester) async {
    await pump(tester);
    CircleAvatar avatar() => tester.widget<CircleAvatar>(
      find.descendant(
        of: find.byTooltip('Account').last,
        matching: find.byType(CircleAvatar),
      ),
    );
    expect(avatar().backgroundColor, AppColors.dark.iconDefault);
    await tester.tap(find.byTooltip('Account').last);
    await tester.pumpAndSettle();
    expect(avatar().backgroundColor, AppColors.dark.actionPrimary);
  });
}

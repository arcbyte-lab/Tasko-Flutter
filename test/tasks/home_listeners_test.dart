import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/screens/home_panel.dart';
import 'package:tasko/tasks/screens/home_view.dart';
import 'package:tasko/tasks/screens/task_detail_page.dart';
import 'package:tasko/tasks/tasks_api.dart';

import '../fixture.dart';

/// Home's listeners on the variants, as Mira (v2-B9). My Workbench's card is
/// in `workbench_test`, the bell and its rows in `notifications_test`.
void main() {
  final now = DateTime(2026, 10, 7, 10); // a Wednesday
  late HomeCubit cubit;

  Future<void> pump(WidgetTester tester, {String? chip = 'tasko-web'}) async {
    tester.view.physicalSize = const Size(393 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = fixtureApi(today: now);
    cubit = HomeCubit(api, now: () => now);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: RepositoryProvider<TasksApi>.value(
          value: api,
          child: BlocProvider.value(
            value: cubit..load().ignore(),
            child: const HomePanel(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (chip != null) {
      await tester.tap(
        find.descendant(of: find.byType(TabChips), matching: find.text(chip)),
      );
      await tester.pumpAndSettle();
    }
  }

  Finder list() => find.descendant(
    of: find.byType(TaskList),
    matching: find.byType(Scrollable),
  );

  Finder day(int d) => find.bySemanticsLabel(RegExp('^Day $d(,|\$)'));

  testWidgets('All Tasks lists every project', (tester) async {
    await pump(tester, chip: null);
    await tester.scrollUntilVisible(
      find.text('Draft API contract'),
      100,
      scrollable: list(),
    );
    expect(
      find.text('Draft API contract'),
      findsOneWidget,
      reason: 'tasko-app',
    );
  });

  testWidgets('a project chip narrows the list to it', (tester) async {
    await pump(tester);
    expect(cubit.state.activeTab?.name, 'tasko-web');
    expect(find.text('Write onboarding copy'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Completed (3)'),
      100,
      scrollable: list(),
    );
    expect(find.text('Draft API contract'), findsNothing, reason: 'tasko-app');
  });

  testWidgets('Completed (n) is folded until tapped', (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(
      find.text('Completed (3)'),
      100,
      scrollable: list(),
    );
    expect(find.text('Set up analytics'), findsNothing);
    // Clear of the floating workbench card.
    await tester.drag(list(), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed (3)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Set up analytics'),
      100,
      scrollable: list(),
    );
    expect(find.text('Set up analytics'), findsOneWidget);
  });

  testWidgets('tapping a day filters the list and shows its chip; the chip '
      'clears it', (tester) async {
    await pump(tester);
    await tester.tap(day(13)); // web-busy-1…4
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget, reason: 'the button, no group');
    expect(find.text('Plan the retro'), findsOneWidget);
    expect(find.text('Write onboarding copy'), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Write onboarding copy'), findsOneWidget);
  });

  testWidgets('scrolling the list folds the month to a week; pulling down '
      'at the top opens it again (home ! scrolled-down)', (tester) async {
    await pump(tester);
    expect(day(20), findsOneWidget);
    await tester.drag(list(), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(cubit.state.showsWeek, isTrue);
    expect(day(20), findsNothing);
    expect(day(7), findsOneWidget);

    await tester.drag(list(), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(cubit.state.showsWeek, isFalse);
    expect(day(20), findsOneWidget);
  });

  testWidgets('a swipe moves the month; TODAY comes back', (tester) async {
    await pump(tester);
    await tester.fling(day(15), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'TODAY'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    expect(cubit.state.selectedDay, DateTime(2026, 10, 7));
  });

  testWidgets('search narrows the list and hides headers; clearing ends it', (
    tester,
  ) async {
    await pump(tester);
    final field = find.descendant(
      of: find.byType(SearchPill),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'DEMO');
    await tester.pumpAndSettle();
    expect(find.text('Prepare the sprint demo'), findsOneWidget);
    expect(find.text('Write onboarding copy'), findsNothing);
    expect(find.text('TOMORROW'), findsNothing);

    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(find.text('Write onboarding copy'), findsOneWidget);
  });

  testWidgets('tapping a task opens its detail; back returns home', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Write onboarding copy'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailPage), findsNothing);
    expect(cubit.state.activeTab?.name, 'tasko-web');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/screens/home_panel.dart';
import 'package:tasko/tasks/screens/home_view.dart';
import 'package:tasko/tasks/task_rules.dart';
import 'package:tasko/tasks/tasks_api.dart';
import 'package:tasko/tasks/widgets/home_calendar.dart';

/// Home v2 (B38, B41): frames `home ! empty`, `home ! default` and
/// `home ! scrolled-down`. Its listeners are in `home_listeners_test`
/// (v2-B9); these drawing cases move to the fixture in v2-B10.
void main() {
  final now = DateTime(2026, 10, 7, 10);
  late HomeCubit cubit;

  Future<void> pump(
    WidgetTester tester, {
    String? chip = 'tasko-web',
    FakeTasksApi? api,
  }) async {
    tester.view.physicalSize = const Size(393 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final fake = api ?? FakeTasksApi(today: now);
    cubit = HomeCubit(fake, now: () => now);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: RepositoryProvider<TasksApi>.value(
          value: fake,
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

  Finder day(int d) => find.bySemanticsLabel(RegExp('^Day $d(,|\$)'));

  // The arcs of [d]'s ring.
  Set<DayMark> ringOf(WidgetTester tester, int d) => {
    for (final p in tester.widgetList<CustomPaint>(
      find.descendant(of: day(d), matching: find.byType(CustomPaint)),
    ))
      if (p.foregroundPainter case final DayRingPainter ring) ...ring.marks,
  };

  testWidgets('home: title, name and role, chips, calendar, grouped list, '
      'and the workbench card', (tester) async {
    await pump(tester, chip: null);
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('Mira'), findsOneWidget);
    expect(find.text('Supervisor @tech'), findsOneWidget);
    final chips = find.descendant(
      of: find.byType(TabChips),
      matching: find.byType(Text),
    );
    expect(
      [for (final t in tester.widgetList<Text>(chips)) t.data],
      ['All Tasks', 'tasko-app', 'tasko-web'],
      reason: 'no division and no Private chip (0033)',
    );
    expect(find.text('October 2026'), findsOneWidget);
    for (final g in ['OVERDUE', 'TOMORROW', 'LATER']) {
      expect(find.text(g), findsOneWidget);
    }
    expect(find.text('TODAY'), findsNWidgets(2)); // the button and the group
    expect(find.text('MY WORKBENCH'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);
  });

  testWidgets('days show rings: one arc per kind of task due (H12)', (
    tester,
  ) async {
    await pump(tester);
    expect(ringOf(tester, 14), isNotEmpty);
    expect(ringOf(tester, 14), isNot(contains(DayMark.overdue)));
    expect(ringOf(tester, 3), {DayMark.overdue}); // Fix login redirect
    expect(ringOf(tester, 10), isEmpty);
  });

  testWidgets('an empty home says so (home ! empty)', (tester) async {
    await pump(tester, chip: null, api: _NoTasks(today: now));
    expect(find.text('No tasks here'), findsOneWidget);
    expect(find.text('Tap + to add one'), findsOneWidget);
  });

  testWidgets('loading shows skeleton rows; a failure offers Retry', (
    tester,
  ) async {
    final api = _FailOnce(today: now);
    tester.view.physicalSize = const Size(393 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    cubit = HomeCubit(api, now: () => now);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: RepositoryProvider<TasksApi>.value(
          value: api,
          child: BlocProvider.value(value: cubit, child: const HomePanel()),
        ),
      ),
    );
    expect(find.byKey(const Key('home-skeleton')), findsOneWidget);
    await cubit.load().catchError((_) {});
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your tasks"), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('MY WORKBENCH'), findsOneWidget);
  });
}

/// Every tab empty.
class _NoTasks extends FakeTasksApi {
  _NoTasks({required super.today});

  @override
  Future<List<Task>> tasksFor(TaskTab tab) async => const [];
}

/// Fails the first `me()`, as when the phone is offline.
class _FailOnce extends FakeTasksApi {
  _FailOnce({required super.today});

  var _failed = false;

  @override
  Future<User> me() async {
    if (!_failed) {
      _failed = true;
      throw Exception('offline');
    }
    return super.me();
  }
}

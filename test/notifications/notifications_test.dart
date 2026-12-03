import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/notifications/notifications_cubit.dart';
import 'package:tasko/tasks/fixture_tasks_api.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/http_tasks_api.dart' show ApiException;
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/screens/home_panel.dart';
import 'package:tasko/tasks/screens/task_detail_page.dart';
import 'package:tasko/tasks/tasks_api.dart';

import '../fixture.dart';

void main() {
  final now = DateTime(2026, 10, 7, 10);

  group('cubit', () {
    late NotificationsCubit cubit;
    final api = fixtureApi(today: now);
    setUp(() async {
      cubit = NotificationsCubit(fixtureApi(today: now));
      await cubit.load();
    });

    test('Mira’s four, newest first, two unread (v2-A6)', () {
      final list = cubit.state!;
      expect(list.map((n) => n.text), [
        'Ana assigned you Prepare the sprint demo',
        'Budi sent Check the onboarding screenshots for review',
        'Ana approved Set up analytics',
        'Ana added you to tasko-app',
      ]);
      expect(list.where((n) => n.unread), hasLength(2));
    });

    test('each row carries what it points at (v2-A8)', () {
      expect(cubit.state!.map((n) => (n.taskId, n.projectId)), [
        (api.idOf('tasks', 'web-tomorrow'), null),
        (api.idOf('tasks', 'web-to-review'), null),
        (api.idOf('tasks', 'web-done'), null),
        (null, api.idOf('projects', 'tasko-app')),
      ]);
    });

    AppNotification row(String id) =>
        cubit.state!.firstWhere((n) => n.id == id);

    test('a task row gives its task, fetched fresh, and is marked read '
        '(0038)', () async {
      final target = await cubit.open(row('n-assigned'));
      expect(target.task?.id, api.idOf('tasks', 'web-tomorrow'));
      expect(target.projectId, isNull);
      expect(row('n-assigned').unread, isFalse);
    });

    test('a project row gives its project', () async {
      final target = await cubit.open(row('n-added'));
      expect(target.task, isNull);
      expect(target.projectId, api.idOf('projects', 'tasko-app'));
    });

    test('a task the viewer can’t open throws 403, as the server', () async {
      final ops = AppNotification(
        id: 'lost',
        text: 'Lost',
        createdAt: now,
        taskId: api.idOf('tasks', 'ops-waiting'), // Mira isn't in ops
      );
      await expectLater(
        cubit.open(ops),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
      );
    });

    test('mark one, then all, read', () async {
      await cubit.markRead(cubit.state!.first);
      expect(cubit.state!.where((n) => n.unread), hasLength(1));
      await cubit.markAllRead();
      expect(cubit.state!.where((n) => n.unread), isEmpty);
    });
  });

  late HomeCubit home;

  /// Home as Mira, with the notifications screen open from the bell.
  Future<void> openBell(WidgetTester tester, {FixtureTasksApi? api}) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final fixture = api ?? fixtureApi(today: now);
    home = HomeCubit(fixture, now: () => now);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: RepositoryProvider<TasksApi>.value(
          value: fixture,
          child: BlocProvider.value(
            value: home..load().ignore(),
            child: const HomePanel(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications, unread'));
    await tester.pumpAndSettle();
  }

  testWidgets('a task row opens the task’s detail (0038)', (tester) async {
    await openBell(tester);
    await tester.tap(find.text('Ana assigned you Prepare the sprint demo'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailPage), findsOneWidget);
    expect(find.text('NOTIFICATIONS'), findsOneWidget); // the back pill
  });

  testWidgets('a project row returns to Home on its chip (0038)', (
    tester,
  ) async {
    await openBell(tester);
    await tester.tap(find.text('Ana added you to tasko-app'));
    await tester.pumpAndSettle();
    expect(find.text('mark all read'), findsNothing);
    expect(home.state.activeTab?.name, 'tasko-app');
  });

  testWidgets('a task the viewer lost says so and stays on the list', (
    tester,
  ) async {
    await openBell(tester, api: _Lost(fixtureJson(), today: now));
    await tester.tap(find.text('Ana assigned you Prepare the sprint demo'));
    await tester.pumpAndSettle();
    expect(find.text('You can no longer open this task'), findsOneWidget);
    expect(find.byType(TaskDetailPage), findsNothing);
    expect(find.text('mark all read'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // the toast leaves
  });

  testWidgets('the bell opens notifications; going back clears the dot', (
    tester,
  ) async {
    await openBell(tester);
    expect(find.text('NEW'), findsOneWidget);
    expect(find.text('EARLIER'), findsOneWidget);
    expect(find.text('Ana added you to tasko-app'), findsOneWidget);

    await tester.tap(find.text('mark all read'));
    await tester.pumpAndSettle();
    expect(find.text('NEW'), findsNothing);
    final markAll = find.widgetWithText(TextButton, 'mark all read');
    expect(tester.widget<TextButton>(markAll).onPressed, isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifications'), findsOneWidget);
    expect(find.byTooltip('Notifications, unread'), findsNothing);
  });
}

/// Every task answers 403, as for one the viewer was removed from.
class _Lost extends FixtureTasksApi {
  _Lost(super.json, {required super.today}) : super.fromJson();

  @override
  Future<Task> task(int id) async => throw const ApiException(403, 'Forbidden');
}

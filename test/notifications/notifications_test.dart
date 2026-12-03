import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/notifications/notifications_cubit.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/screens/home_panel.dart';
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

    test('mark one, then all, read', () async {
      await cubit.markRead(cubit.state!.first);
      expect(cubit.state!.where((n) => n.unread), hasLength(1));
      await cubit.markAllRead();
      expect(cubit.state!.where((n) => n.unread), isEmpty);
    });
  });

  testWidgets('the bell opens notifications; going back clears the dot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = fixtureApi(today: now);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: RepositoryProvider<TasksApi>.value(
          value: api,
          child: BlocProvider(
            create: (_) => HomeCubit(api, now: () => now)..load(),
            child: const HomePanel(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifications, unread'));
    await tester.pumpAndSettle();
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

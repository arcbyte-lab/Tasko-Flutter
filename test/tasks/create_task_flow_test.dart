import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/screens/create_task_sheet.dart';
import 'package:tasko/tasks/tasks_api.dart';

import '../open_from_button.dart';

void main() {
  final now = DateTime(2026, 10, 7, 10);

  // What the sheet returned on done; null on cancel.
  Task? created;

  // Opens the create sheet as home did before the rails went (B32); the
  // create ring brings it back on home in B39. "my tasks" starts in private
  // and lets the user pick the tab (decision 0017).
  Future<void> openSheet(WidgetTester tester, String tab) async {
    created = null;
    final api = FakeTasksApi(today: now);
    final tabs = await api.myTabs();
    final mine = tab == 'my tasks';
    final target = tabs.firstWhere((t) => t.name == (mine ? 'private' : tab));
    await openFromButton(
      tester,
      (context) async => created = await showCreateTaskSheet(
        context,
        api: api,
        tab: target,
        tabs: mine ? tabs : null,
        today: now,
      ),
    );
  }

  testWidgets('a team task: pick priority, date and assignee, then done', (
    tester,
  ) async {
    await openSheet(tester, 'tasko-web');
    for (final chip in ['due date', 'medium', 'me', 'no proof']) {
      expect(find.text(chip), findsOneWidget);
    }
    expect(find.textContaining('▾'), findsNothing); // no tab chip here
    final done = find.widgetWithText(FilledButton, 'done');
    expect(tester.widget<FilledButton>(done).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'Prepare demo');

    await tester.tap(find.text('medium'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('high'));
    await tester.tap(find.widgetWithText(FilledButton, 'done').last);
    await tester.pumpAndSettle();
    expect(find.text('high'), findsOneWidget);

    await tester.tap(find.text('due date'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Due 9'));
    await tester.tap(find.widgetWithText(FilledButton, 'done').last);
    await tester.pumpAndSettle();
    expect(find.text('Oct 9, 09:00'), findsOneWidget);

    await tester.tap(find.text('me'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'an');
    await tester.pumpAndSettle();
    expect(find.text('Budi'), findsNothing);
    await tester.tap(find.text('Ana'));
    await tester.tap(find.widgetWithText(FilledButton, 'done').last);
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'done'));
    await tester.pumpAndSettle();
    expect(find.text('new task'), findsNothing);
    expect(created?.name, 'Prepare demo');
    expect(created?.priority, Priority.high);
  });

  testWidgets('cancel in a picker keeps the old value', (tester) async {
    await openSheet(tester, 'tasko-web');
    await tester.tap(find.text('medium'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('urgent'));
    await tester.tap(find.text('cancel'));
    await tester.pumpAndSettle();
    expect(find.text('medium'), findsOneWidget);
  });

  testWidgets('the proof chip shows the undecided-action message', (
    tester,
  ) async {
    await openSheet(tester, 'tasko-web');
    await tester.tap(find.text('no proof'));
    await tester.pump();
    expect(find.text('action: choose proof type'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('action: choose proof type'), findsNothing);
  });

  testWidgets('from my tasks: pick the tab, then create there (0017)', (
    tester,
  ) async {
    await openSheet(tester, 'my tasks');
    expect(find.text('private ▾'), findsOneWidget);
    expect(find.text('me'), findsNothing);

    await tester.tap(find.text('private ▾'));
    await tester.pumpAndSettle();
    expect(find.text('CREATE IN'), findsOneWidget);
    await tester.tap(find.text('tasko-web').last);
    await tester.tap(find.widgetWithText(FilledButton, 'done').last);
    await tester.pumpAndSettle();
    expect(find.text('tasko-web ▾'), findsOneWidget);
    expect(find.text('me'), findsOneWidget);
    expect(find.text('no proof'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Prepare demo');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'done'));
    await tester.pumpAndSettle();
    expect(find.text('new task'), findsNothing);
    expect(created?.name, 'Prepare demo');
  });

  testWidgets('back to private drops the assignee chip', (tester) async {
    await openSheet(tester, 'my tasks');
    await tester.tap(find.text('private ▾'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('tech').last);
    await tester.tap(find.widgetWithText(FilledButton, 'done').last);
    await tester.pumpAndSettle();
    expect(find.text('me'), findsOneWidget);

    await tester.tap(find.text('tech ▾'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('private').last);
    await tester.tap(find.widgetWithText(FilledButton, 'done').last);
    await tester.pumpAndSettle();
    expect(find.text('me'), findsNothing);
    expect(find.text('no proof'), findsNothing);
  });

  testWidgets('a personal task has only due date and priority', (tester) async {
    await openSheet(tester, 'private');
    expect(find.text('due date'), findsOneWidget);
    expect(find.text('medium'), findsOneWidget);
    expect(find.text('me'), findsNothing);
    expect(find.text('no proof'), findsNothing);
  });
}

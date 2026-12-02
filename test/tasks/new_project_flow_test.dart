import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/screens/new_project_sheet.dart';
import 'package:tasko/tasks/task_rules.dart';
import 'package:tasko/tasks/tasks_api.dart';

import '../open_from_button.dart';

/// Mira with no roles anywhere: a plain member of everything.
class _PlainMember extends FakeTasksApi {
  _PlainMember({required super.today});

  @override
  Future<List<TaskTab>> myTabs() async => [
    for (final t in await super.myTabs()) TaskTab(t.kind, t.id, t.name),
  ];
}

void main() {
  final now = DateTime(2026, 10, 7, 10);

  testWidgets('a division lead creates a project', (tester) async {
    final api = FakeTasksApi(today: now);
    final divisions = (await api.myTabs()).where(canCreateProject).toList();
    TaskTab? made;
    await openFromButton(
      tester,
      (context) async => made = await showNewProjectSheet(
        context,
        api: api,
        divisions: divisions,
        today: now,
      ),
    );

    // Only one division to choose from, so no division chip.
    expect(find.byTooltip('Division'), findsNothing);
    final done = find.widgetWithText(FilledButton, 'done');
    expect(tester.widget<FilledButton>(done).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Launch');
    await tester.pump();
    await tester.tap(done);
    await tester.pumpAndSettle();

    expect(find.byType(NewProjectForm), findsNothing);
    expect(made?.name, 'Launch');
    expect(made?.role, 'owner');
  });

  // The create menu (B39) shows New Project only where this holds.
  test('a plain member may not create a project', () async {
    final tabs = await _PlainMember(today: now).myTabs();
    expect(tabs.where(canCreateProject), isEmpty);
  });
}

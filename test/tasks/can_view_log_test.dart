import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/tasks_api.dart';

/// The app shows no activity log (0034), but Task Detail still carries
/// `canViewLog`: the viewer leads the task's tab, which lets them edit it.
void main() {
  test('Task Detail says when the viewer leads the task\'s tab', () async {
    final api = FakeTasksApi(today: DateTime(2026, 10, 7));
    final web = await api.tasksFor(FakeTasksApi.taskoWeb);
    final deploy = web.firstWhere((t) => t.name == 'Deploy staging');
    expect((await api.detail(deploy)).canViewLog, isTrue, reason: 'owner');

    final app = await api.tasksFor(FakeTasksApi.taskoApp);
    final ci = app.firstWhere((t) => t.name == 'Set up CI');
    expect((await api.detail(ci)).canViewLog, isFalse, reason: 'member');
  });
}

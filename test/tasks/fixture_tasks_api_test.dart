import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/http_tasks_api.dart' show ApiException;
import 'package:tasko/tasks/models.dart';

import '../fixture.dart';

/// v2-B2: the fake built from the exported variants answers as staging would.
void main() {
  final today = DateTime(2026, 10, 7, 10);

  test('Mira’s tabs are the variants’ tabs, with her roles; a cancelled '
      'project is left out, as /tabs does (v2-A7)', () async {
    final api = fixtureApi(today: today);
    final tabs = await api.myTabs();
    expect(tabs.map((t) => (t.name, t.role)), [
      ('private', null),
      ('tech', 'member'),
      ('tasko-web', 'owner'),
      ('tasko-app', 'member'),
      ('old-site', 'member'),
    ]);
    expect(tabs.any((t) => t.cancelled), isFalse);
    // Its tasks still open, read-only, on their own route.
    final cms = await api.detail(api.taskOf('cms-frozen'));
    expect((cms.tab.name, cms.tab.cancelled), ('legacy-cms', true));
  });

  test('a task’s ids, code, creator and proof rule match the fixture', () {
    final api = fixtureApi(today: today);
    final t = api.taskOf('web-review');
    expect(t.id, api.idOf('tasks', 'web-review'));
    expect(t.code, matches(RegExp(r'^TECH-\d{4}$')));
    expect(t.assigneeId, api.idOf('users', 'budi'));
    expect(t.creatorId, api.idOf('users', 'ana'));
    expect(t.proofRule, ProofKind.link);
    expect(api.taskOf('web-waiting').proofRule, isNull);
  });

  test('tabs hold their own tasks: a division tab only tasks with no '
      'project', () async {
    final api = fixtureApi(today: today);
    final tabs = await api.myTabs();
    final tech = await api.tasksFor(tabs.firstWhere((t) => t.name == 'tech'));
    expect(tech.map((t) => t.name).take(2), [
      'Renew SSL certificate',
      'Rotate server keys',
    ]);
    // Then the occurrences of tech's recurring tasks (F8), all with no project.
    expect(tech.skip(2).map((t) => t.name).toSet(), {
      'Standup notes',
      'Sprint report',
      'Server backup check',
      'Monthly invoice export',
      'Old deploy checklist',
      'Clean the shared drive',
    });
    final private = await api.tasksFor(TaskTab.private);
    expect(private.map((t) => t.status), [
      TaskStatus.todo,
      TaskStatus.inProgress,
      TaskStatus.done,
    ]);
  });

  test('a due date lands on the right day for a given today', () {
    final t = fixtureApi(today: today).taskOf('web-waiting'); // 2 days ahead
    expect(t.dueDate, DateTime(2026, 10, 9));
    final late = fixtureApi(
      today: DateTime(2026, 12, 31),
    ).taskOf('web-waiting');
    expect(late.dueDate, DateTime(2027, 1, 2));
  });

  test('Hana must change her password', () async {
    expect(
      (await fixtureApi(today: today, viewer: 'hana').me()).mustChangePassword,
      isTrue,
    );
    expect((await fixtureApi(today: today).me()).mustChangePassword, isFalse);
  });

  test('Hana changes her password with the server’s checks', () async {
    final api = fixtureApi(today: today, viewer: 'hana');
    await expectLater(
      api.changePassword('wrong', 'new-password'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    await expectLater(
      api.changePassword('password', 'short'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 400)),
    );
    expect((await api.me()).mustChangePassword, isTrue);
    await api.changePassword('password', 'new-password');
    expect((await api.me()).mustChangePassword, isFalse);
  });

  test('division members carry join dates; Ana is the first lead', () async {
    final api = fixtureApi(today: today);
    final tech = (await api.myTabs()).firstWhere((t) => t.name == 'tech');
    final leads =
        (await api.membersOf(
            tech,
          )).where((m) => m.role == 'admin' || m.role == 'supervisor').toList()
          ..sort((a, b) => a.joinedAt!.compareTo(b.joinedAt!));
    expect(leads.first.user.name, 'Ana');
  });

  test('detail: a reviewer decides (0040), the proof is there, a cancelled '
      'project is read-only', () async {
    final ana = fixtureApi(today: today, viewer: 'ana');
    final review = await ana.detail(ana.taskOf('web-review'));
    expect(review.canReview, isTrue);
    expect(review.proof?.kind, ProofKind.link);

    // Mira owns tasko-web, so she reviews its tasks too; Budi is assigned.
    final mira = fixtureApi(today: today);
    expect((await mira.detail(mira.taskOf('web-review'))).canReview, isTrue);
    final budi = fixtureApi(today: today, viewer: 'budi');
    expect((await budi.detail(budi.taskOf('web-review'))).canReview, isFalse);
    expect((await mira.detail(mira.taskOf('cms-frozen'))).readOnly, isTrue);
  });

  test('a status change persists in memory', () async {
    final api = fixtureApi(today: today);
    final t = api.taskOf('web-waiting');
    await api.setStatus(t, TaskStatus.inProgress);
    expect(api.taskOf('web-waiting').status, TaskStatus.inProgress);
    final web = (await api.myTabs()).firstWhere((t) => t.name == 'tasko-web');
    expect(
      (await api.tasksFor(web)).firstWhere((x) => x.id == t.id).status,
      TaskStatus.inProgress,
    );
  });

  test('a project tab lists top-level live tasks; sub-tasks sit under their '
      'parent; archived ones are gone (v2-A11)', () async {
    final api = fixtureApi(today: DateTime(2026, 10, 7), viewer: 'budi');
    final tab = (await api.myTabs()).firstWhere(
      (t) => t.name == 'brand-refresh',
    );
    final tasks = await api.tasksFor(tab);
    expect(tasks, hasLength(6));
    expect(tasks.map((t) => t.name), isNot(contains('Old mascot sketches')));
    expect(tasks.map((t) => t.name), isNot(contains('Write the hero copy')));
    final parent = tasks.firstWhere((t) => t.name == 'Build the landing page');
    final detail = await api.detail(parent);
    expect(detail.subtasks.map((t) => t.name), [
      'Write the hero copy',
      'Set up the page template',
    ]);
  });
}

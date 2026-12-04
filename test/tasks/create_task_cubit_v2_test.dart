import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/create_task_cubit.dart';
import 'package:tasko/tasks/fixture_tasks_api.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/http_tasks_api.dart' show ApiException;
import 'package:tasko/tasks/models.dart';

import '../fixture.dart';

/// v2-B21: creating a task with a proof rule (0030), and who reviews it
/// (0040: a project task's creator, PIC or owner; a division task's creator,
/// admins or supervisors), on the fixture.
void main() {
  final today = DateTime(2026, 10, 7);
  FixtureTasksApi api(String viewer) =>
      fixtureApi(today: today, viewer: viewer);
  Future<TaskTab> tab(FixtureTasksApi a, String name) async =>
      (await a.myTabs()).firstWhere((t) => t.name == name);

  group('create', () {
    test('Done is off for a blank title', () async {
      final a = api('mira');
      final c = CreateTaskCubit(a, await tab(a, 'tasko-web'))..setName('  ');
      expect(c.state.canSubmit, isFalse);
      c.setName('Ship it');
      expect(c.state.canSubmit, isTrue);
    });

    test('a proof rule is sent, and the task shows on Home', () async {
      final a = api('mira');
      final web = await tab(a, 'tasko-web');
      final home = HomeCubit(a, now: () => today);
      await home.load();
      final c = CreateTaskCubit(a, web);
      await c.load();
      final budi = c.state.members.firstWhere((m) => m.user.name == 'Budi');
      c
        ..setName('Upload the banners')
        ..setAssignee(budi)
        ..setProofRule(ProofKind.image)
        ..setDueDate(DateTime(2026, 10, 9, 9));
      final t = (await c.submit())!;
      expect(t.proofRule, ProofKind.image);
      expect(t.assigneeId, budi.user.id);
      await home.selectTab(web);
      await home.reload();
      expect(
        home.state.listed.map((t) => t.name),
        contains('Upload the banners'),
      );
    });

    test(
      'moving tabs keeps an assignee who is in both, clears one who is not',
      () async {
        final a = api('mira');
        final c = CreateTaskCubit(a, await tab(a, 'tasko-web'));
        await c.load();
        final ana = c.state.members.firstWhere((m) => m.user.name == 'Ana');
        final rangga = c.state.members.firstWhere(
          (m) => m.user.name.startsWith('Rangga'),
        );
        c.setAssignee(ana);
        await c.setTab(await tab(a, 'tasko-app')); // Ana owns tasko-app
        expect(c.state.assignee?.user.name, 'Ana');
        await c.setTab(await tab(a, 'tasko-web'));
        c.setAssignee(rangga);
        await c.setTab(await tab(a, 'tasko-app')); // Rangga isn't in it
        expect(c.state.assignee?.user.name, isNot(startsWith('Rangga')));
      },
    );

    test('a private task drops the proof rule', () async {
      final a = api('mira');
      final c = CreateTaskCubit(a, await tab(a, 'tasko-web'))
        ..setProofRule(ProofKind.link);
      await c.setTab(TaskTab.private);
      expect(c.state.proofRule, isNull);
      c.setName('Buy milk');
      final t = (await c.submit())!;
      expect(t.personal, isTrue);
      expect(t.proofRule, isNull);
    });

    test('a failure keeps the draft and says so', () async {
      final refusing = _Refusing(today);
      final r = CreateTaskCubit(refusing, TaskTab.private)..setName('Ship it');
      expect(await r.submit(), isNull);
      expect(r.state.failed, isTrue);
      expect(r.state.submitting, isFalse);
      expect(r.state.name, 'Ship it');
    });
  });

  group('who reviews (0040)', () {
    /// [creator] makes a task in [place] with a link proof for [assignee],
    /// who sends it to review; then [who] tries to approve it.
    Future<bool> approves(
      String creator,
      String place,
      String assignee,
      String who,
    ) async {
      final a = api(creator);
      final t0 = await a.createTask(
        await tab(a, place),
        name: 'Check it',
        priority: Priority.medium,
        assigneeId: a.idOf('users', assignee),
        proofRule: ProofKind.link,
      );
      a.viewAs(assignee);
      await a.setStatus(t0, TaskStatus.inProgress);
      await a.setStatus(
        await a.task(t0.id),
        TaskStatus.review,
        proofUrl: 'https://x',
      );
      a.viewAs(who);
      try {
        await a.review(await a.task(t0.id), approve: true);
        return true;
      } on ApiException {
        return false;
      }
    }

    test(
      'a project task: its creator, the PIC, the owner; not a member',
      () async {
        expect(await approves('budi', 'tasko-web', 'rangga', 'budi'), isTrue);
        expect(await approves('budi', 'tasko-web', 'rangga', 'ana'), isTrue);
        expect(await approves('budi', 'tasko-web', 'rangga', 'mira'), isTrue);
        expect(await approves('budi', 'tasko-web', 'rangga', 'dimas'), isFalse);
      },
    );

    test(
      'a division task: its creator, the admins and supervisors; not a member',
      () async {
        expect(await approves('budi', 'tech', 'mira', 'budi'), isTrue);
        expect(await approves('budi', 'tech', 'mira', 'citra'), isTrue);
        expect(await approves('budi', 'tech', 'mira', 'rangga'), isFalse);
      },
    );

    test('self-review is allowed', () async {
      expect(await approves('mira', 'tasko-web', 'ana', 'ana'), isTrue);
    });
  });
}

class _Refusing extends FixtureTasksApi {
  _Refusing(DateTime today) : super.fromJson(fixtureJson(), today: today);

  @override
  Future<Task> createTask(
    TaskTab tab, {
    required String name,
    String? description,
    required Priority priority,
    DateTime? dueDate,
    int? assigneeId,
    ProofKind? proofRule,
    Repeat? repeat,
  }) async => throw const ApiException(500, 'down');
}

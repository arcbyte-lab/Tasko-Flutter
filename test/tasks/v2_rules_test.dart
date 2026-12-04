import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/task_rules.dart';

/// v2-B1: the rules the v2 domain model adds (decisions 0040, 0007, 0029).
void main() {
  const mira = User(id: 1, name: 'Mira');
  const ana = User(id: 2, name: 'Ana');
  const budi = User(id: 3, name: 'Budi');
  const citra = User(id: 4, name: 'Citra');

  Task task({
    TaskStatus status = TaskStatus.inProgress,
    ProofKind? proof = ProofKind.image,
    int? assignee = 1,
    int creator = 2,
    bool personal = false,
  }) => Task(
    id: 1,
    name: 'Fix login redirect',
    status: status,
    proofRule: proof,
    assigneeId: assignee,
    creatorId: creator,
    personal: personal,
  );

  // Ana created the task, Mira is assigned; Citra manages where it lives.
  const web = TaskTab(TabKind.project, 1, 'tasko-web');
  TaskTab as(String? role, [TabKind kind = TabKind.project]) =>
      TaskTab(kind, 1, 'here', role: role);

  group('review (0040)', () {
    test('a project task: its creator, its PIC or its owner', () {
      final t = task(status: TaskStatus.review);
      expect(canDecideReview(t, as('member'), ana.id), isTrue); // creator
      expect(canDecideReview(t, as('person-in-charge'), citra.id), isTrue);
      expect(canDecideReview(t, as('owner'), citra.id), isTrue);
      expect(canDecideReview(t, as('member'), citra.id), isFalse);
      expect(canDecideReview(t, as('viewer'), budi.id), isFalse);
    });

    test(
      "a division task: its creator, or the division's admins and supervisors",
      () {
        final t = task(status: TaskStatus.review);
        expect(
          canDecideReview(t, as('member', TabKind.division), ana.id),
          isTrue,
        );
        expect(
          canDecideReview(t, as('admin', TabKind.division), citra.id),
          isTrue,
        );
        expect(
          canDecideReview(t, as('supervisor', TabKind.division), citra.id),
          isTrue,
        );
        expect(
          canDecideReview(t, as('member', TabKind.division), citra.id),
          isFalse,
        );
      },
    );

    test('only in review; the assignee may review their own task', () {
      expect(canDecideReview(task(), as('owner'), citra.id), isFalse);
      final own = task(status: TaskStatus.review, assignee: 4);
      expect(canDecideReview(own, as('person-in-charge'), citra.id), isTrue);
    });

    test('a personal task has no reviewer', () {
      expect(
        isReviewer(task(personal: true, creator: 1), as(null), mira.id),
        isFalse,
      );
    });

    test('nobody decides in a cancelled project (0029)', () {
      expect(
        canDecideReview(
          task(status: TaskStatus.review),
          as('owner'),
          citra.id,
          readOnly: true,
        ),
        isFalse,
      );
    });
  });

  group('editing (0007, 0040)', () {
    test('the assignee and the reviewers edit; others do not', () {
      final t = task();
      expect(canEditTask(t, as('member'), mira.id), isTrue); // assignee
      expect(canEditTask(t, as('member'), ana.id), isTrue); // creator
      expect(canEditTask(t, as('person-in-charge'), citra.id), isTrue);
      expect(canEditTask(t, as('member'), budi.id), isFalse);
    });

    test('only the reviewers change the assignee', () {
      final t = task();
      expect(canChangeAssignee(t, as('member'), ana.id), isTrue);
      expect(canChangeAssignee(t, as('owner'), citra.id), isTrue);
      expect(canChangeAssignee(t, as('member'), mira.id), isFalse);
    });

    test('a personal task is its owner’s', () {
      final t = task(personal: true, creator: 1, proof: null);
      expect(canEditTask(t, TaskTab.private, mira.id), isTrue);
      expect(canEditTask(t, TaskTab.private, ana.id), isFalse);
      expect(canChangeAssignee(t, TaskTab.private, mira.id), isFalse);
    });

    test('a cancelled project is read-only (0029)', () {
      const cms = TaskTab(
        TabKind.project,
        4,
        'legacy-cms',
        status: ProjectStatus.cancelled,
      );
      expect(isReadOnly(cms), isTrue);
      expect(isReadOnly(web), isFalse);
      expect(
        canEditTask(task(), as('owner'), ana.id, readOnly: isReadOnly(cms)),
        isFalse,
      );
      expect(
        canChangeAssignee(
          task(),
          as('owner'),
          ana.id,
          readOnly: isReadOnly(cms),
        ),
        isFalse,
      );
    });
  });
}

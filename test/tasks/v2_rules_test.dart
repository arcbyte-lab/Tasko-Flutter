import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/task_rules.dart';

/// v2-B1: the rules the v2 domain model adds (decisions 0036, 0007, 0029).
void main() {
  const mira = User(id: 1, name: 'Mira');
  const ana = User(id: 2, name: 'Ana');
  const budi = User(id: 3, name: 'Budi');
  const citra = User(id: 4, name: 'Citra');
  final longAgo = DateTime(2025, 1, 1);
  final later = DateTime(2026, 1, 1);

  Task task({
    TaskStatus status = TaskStatus.inProgress,
    ProofKind? proof = ProofKind.image,
    int? assignee = 1,
    int creator = 2,
    int? reviewer = 4,
    bool personal = false,
  }) => Task(
    id: 1,
    name: 'Fix login redirect',
    status: status,
    proofRule: proof,
    assigneeId: assignee,
    creatorId: creator,
    reviewerId: proof == null ? null : reviewer,
    personal: personal,
  );

  group('defaultReviewerId (0036)', () {
    test('none without a proof rule', () {
      expect(
        defaultReviewerId(
          proofRule: null,
          projectMembers: [const Member(ana, 'person-in-charge')],
        ),
        isNull,
      );
    });

    test('a project task: its person-in-charge', () {
      expect(
        defaultReviewerId(
          proofRule: ProofKind.link,
          projectMembers: [
            const Member(mira, 'owner'),
            const Member(ana, 'person-in-charge'),
          ],
          divisionMembers: [Member(citra, 'admin', joinedAt: longAgo)],
        ),
        ana.id,
      );
    });

    test('a division task, or a project with no PIC: the first lead by '
        'join date', () {
      final division = [
        Member(mira, 'member', joinedAt: DateTime(2020)),
        Member(ana, 'admin', joinedAt: later),
        Member(citra, 'supervisor', joinedAt: longAgo),
      ];
      expect(
        defaultReviewerId(proofRule: ProofKind.file, divisionMembers: division),
        citra.id,
      );
      expect(
        defaultReviewerId(
          proofRule: ProofKind.file,
          projectMembers: [const Member(budi, 'member')],
          divisionMembers: division,
        ),
        citra.id,
      );
    });

    test(
      'a tie on join date keeps the list order; an unknown date is last',
      () {
        expect(
          defaultReviewerId(
            proofRule: ProofKind.image,
            divisionMembers: [
              const Member(budi, 'admin'),
              Member(ana, 'admin', joinedAt: later),
              Member(citra, 'admin', joinedAt: later),
            ],
          ),
          ana.id,
        );
      },
    );

    test('a recurring occurrence: the schedule’s creator', () {
      const schedule = RecurringTask(
        id: 1,
        divisionId: 1,
        creatorId: 3,
        name: 'Standup notes',
        rule: Repeat(),
      );
      expect(
        defaultReviewerId(
          proofRule: ProofKind.image,
          projectMembers: [const Member(ana, 'person-in-charge')],
          schedule: schedule,
        ),
        budi.id,
      );
    });
  });

  group('review (0036)', () {
    test('only the named reviewer decides, and only in review', () {
      final inReview = task(status: TaskStatus.review);
      expect(canDecideReview(inReview, citra.id), isTrue);
      expect(canDecideReview(inReview, ana.id), isFalse); // the creator
      expect(canDecideReview(task(), citra.id), isFalse); // not in review
    });

    test('the assignee may review their own task', () {
      final own = task(status: TaskStatus.review, assignee: 1, reviewer: 1);
      expect(canDecideReview(own, mira.id), isTrue);
    });

    test('a task with no proof rule has no reviewer', () {
      expect(isReviewer(task(proof: null, reviewer: 4), citra.id), isFalse);
    });

    test('nobody decides in a cancelled project (0029)', () {
      expect(
        canDecideReview(
          task(status: TaskStatus.review),
          citra.id,
          readOnly: true,
        ),
        isFalse,
      );
    });
  });

  group('editing (0007, 0036)', () {
    test('assignee, creator and reviewer edit; others do not', () {
      final t = task();
      for (final id in [mira.id, ana.id, citra.id]) {
        expect(canEditTask(t, id), isTrue, reason: '$id');
      }
      expect(canEditTask(t, budi.id), isFalse);
    });

    test('only the creator and the reviewer change the assignee', () {
      final t = task();
      expect(canChangeAssignee(t, ana.id), isTrue);
      expect(canChangeAssignee(t, citra.id), isTrue);
      expect(canChangeAssignee(t, mira.id), isFalse); // the assignee
    });

    test('a personal task is its owner’s', () {
      final t = task(personal: true, creator: 1, proof: null);
      expect(canEditTask(t, mira.id), isTrue);
      expect(canEditTask(t, ana.id), isFalse);
      expect(canChangeAssignee(t, mira.id), isFalse);
    });

    test('a cancelled project is read-only (0029)', () {
      const cms = TaskTab(
        TabKind.project,
        4,
        'legacy-cms',
        status: ProjectStatus.cancelled,
      );
      const web = TaskTab(
        TabKind.project,
        1,
        'tasko-web',
        status: ProjectStatus.inProgress,
      );
      expect(isReadOnly(cms), isTrue);
      expect(isReadOnly(web), isFalse);
      expect(canEditTask(task(), ana.id, readOnly: isReadOnly(cms)), isFalse);
      expect(
        canChangeAssignee(task(), ana.id, readOnly: isReadOnly(cms)),
        isFalse,
      );
    });
  });
}

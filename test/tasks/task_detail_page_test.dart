import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/screens/task_detail_page.dart';
import 'package:tasko/tasks/task_detail_cubit.dart';
import 'package:tasko/tasks/task_rules.dart';

/// B44: each state of Task Detail v2 renders from fixture data.
void main() {
  final today = DateTime(2026, 10, 7, 10);
  const me = User(id: 1, name: 'Mira');
  const ana = User(id: 2, name: 'Ana');
  const web = TaskTab(TabKind.project, 2, 'tasko-web');

  Task task(
    TaskStatus s, {
    ProofKind? proof,
    int? parentId,
    int assignee = 1,
  }) => Task(
    id: 42,
    name: 'Fix login redirect',
    code: 'TW-0042',
    status: s,
    priority: Priority.urgent,
    dueDate: DateTime(2026, 10, 3, 17),
    assigneeId: assignee,
    proofRule: proof,
    parentId: parentId,
  );

  Task sub(int id, String name, TaskStatus s, {ProofKind? proof}) => Task(
    id: id,
    name: name,
    status: s,
    assigneeId: id.isEven ? 2 : 1,
    parentId: 42,
    proofRule: proof,
  );

  final subtasks = [
    sub(51, 'Reproduce on Safari', TaskStatus.done),
    sub(52, 'Store return URL', TaskStatus.waiting),
    sub(53, 'Add redirect test', TaskStatus.waiting, proof: ProofKind.image),
  ];

  TaskDetailState loaded(
    Task t, {
    List<Task> subs = const [],
    bool canReview = false,
    bool readOnly = false,
  }) => TaskDetailState(
    task: t,
    me: me,
    members: const [Member(me, 'member'), Member(ana, 'owner')],
    detail: TaskDetail(
      tab: web,
      subtasks: subs,
      assignee: me,
      canReview: canReview,
      readOnly: readOnly,
    ),
  );

  final ticked = <Task>[];
  var retried = 0;

  Future<void> show(WidgetTester tester, TaskDetailState state) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    ticked.clear();
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: TaskDetailPage(
          state: state,
          today: today,
          from: 'MY WORKBENCH',
          onBack: () {},
          onRetry: () => retried++,
          onProofs: () {},
          onExtension: () {},
          onDiscussion: () {},
          onEdit: () {},
          onMore: () {},
          onTickSubtask: ticked.add,
          onAddSubtask: (_) {},
          onOpenSubtask: (_) {},
          onStartWorking: () {},
          onMarkDone: () {},
          onSubmitProof: () {},
          onApprove: () {},
          onReject: () {},
        ),
      ),
    );
    await tester.pump();
  }

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<ButtonStyleButton>(button(label)).onPressed != null;

  testWidgets('loading shows the skeleton and no status card', (tester) async {
    await show(tester, TaskDetailState(task: task(TaskStatus.waiting)));
    expect(find.byKey(const Key('task-detail-skeleton')), findsOneWidget);
    expect(find.byKey(const Key('status-card')), findsNothing);
  });

  testWidgets('a failed load offers Retry', (tester) async {
    retried = 0;
    await show(
      tester,
      TaskDetailState(task: task(TaskStatus.waiting), failed: true),
    );
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });

  testWidgets('the header: back pill, title, code, place, late due date', (
    tester,
  ) async {
    await show(tester, loaded(task(TaskStatus.waiting)));
    expect(find.text('MY WORKBENCH'), findsOneWidget);
    expect(find.text('Fix login redirect'), findsOneWidget);
    expect(find.text('TW-0042'), findsOneWidget);
    expect(find.text('tasko-web'), findsOneWidget);
    expect(find.text('Urgent'), findsOneWidget);
    expect(find.text('Due Oct 3, 17:00 · 4d late'), findsOneWidget);
    expect(find.text('Me'), findsOneWidget);
  });

  testWidgets('each status puts the stepper there with its button', (
    tester,
  ) async {
    for (final (status, proof, label) in [
      (TaskStatus.waiting, null, 'Start Working'),
      (TaskStatus.inProgress, null, 'Mark done'),
      (TaskStatus.inProgress, ProofKind.image, 'Submit proof'),
      (TaskStatus.review, ProofKind.image, 'Waiting for review'),
    ]) {
      await show(tester, loaded(task(status, proof: proof)));
      expect(find.byKey(ValueKey('stepper-${status.name}')), findsOneWidget);
      expect(button(label), findsOneWidget, reason: label);
    }
    await show(tester, loaded(task(TaskStatus.done)));
    expect(find.byKey(const ValueKey('stepper-done')), findsOneWidget);
    expect(find.text('Start Working'), findsNothing);
    expect(find.text('Mark done'), findsNothing);
  });

  testWidgets('a reviewer gets Approve and Reject', (tester) async {
    await show(
      tester,
      loaded(task(TaskStatus.review, proof: ProofKind.image), canReview: true),
    );
    expect(button('Approve'), findsOneWidget);
    expect(button('Reject'), findsOneWidget);
  });

  testWidgets('someone else’s task shows the stepper and no button', (
    tester,
  ) async {
    await show(tester, loaded(task(TaskStatus.waiting, assignee: 2)));
    expect(find.byKey(const Key('status-card')), findsOneWidget);
    expect(find.text('Start Working'), findsNothing);
  });

  testWidgets('sub-tasks: "1 of 3", names, boxes only without proof', (
    tester,
  ) async {
    await show(tester, loaded(task(TaskStatus.waiting), subs: subtasks));
    expect(find.text('SUB TASKS'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);

    Checkbox box(int id) => tester.widget<Checkbox>(
      find.descendant(
        of: find.byKey(ValueKey('subtask-$id')),
        matching: find.byType(Checkbox),
      ),
    );
    expect(box(51).value, isTrue);
    expect(box(52).onChanged, isNotNull);
    expect(box(53).onChanged, isNull); // needs a proof: its own detail

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('subtask-52')),
        matching: find.byType(Checkbox),
      ),
    );
    expect(ticked.single.id, 52);
  });

  testWidgets('an open sub-task holds Mark done and Submit proof', (
    tester,
  ) async {
    await show(tester, loaded(task(TaskStatus.inProgress), subs: subtasks));
    expect(enabled(tester, 'Mark done'), isFalse);
    expect(find.text('1 of 3 sub-tasks done'), findsOneWidget);

    await show(
      tester,
      loaded(
        task(TaskStatus.inProgress, proof: ProofKind.image),
        subs: subtasks,
      ),
    );
    expect(enabled(tester, 'Submit proof'), isFalse);

    final allDone = [
      for (final s in subtasks) s.copyWith(status: TaskStatus.done),
    ];
    await show(tester, loaded(task(TaskStatus.inProgress), subs: allDone));
    expect(enabled(tester, 'Mark done'), isTrue);
    expect(find.text('3 of 3 sub-tasks done'), findsNothing);
  });

  testWidgets('a sub-task’s own detail has no sub-tasks section', (
    tester,
  ) async {
    await show(tester, loaded(task(TaskStatus.waiting, parentId: 7)));
    expect(find.text('SUB TASKS'), findsNothing);
    expect(find.text('+ Add sub-task'), findsNothing);
    expect(button('Start Working'), findsOneWidget);
  });

  testWidgets('a cancelled project’s task is read-only', (tester) async {
    await show(
      tester,
      loaded(task(TaskStatus.waiting), subs: subtasks, readOnly: true),
    );
    expect(find.text('Start Working'), findsNothing);
    expect(find.text('+ Add sub-task'), findsNothing);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.byTooltip('More'), findsNothing);
    expect(find.byTooltip('Discussion'), findsOneWidget);
    for (final c in tester.widgetList<Checkbox>(find.byType(Checkbox))) {
      expect(c.onChanged, isNull);
    }
  });

  test('stepsFor: personal tasks skip review', () {
    expect(
      stepsFor(
        const Task(id: 1, name: 'x', status: TaskStatus.todo, personal: true),
      ),
      [TaskStatus.todo, TaskStatus.inProgress, TaskStatus.done],
    );
    expect(stepsFor(task(TaskStatus.waiting)).length, 4);
  });

  test('dueNote, isGated, canTickSubtask', () {
    expect(dueNote(task(TaskStatus.waiting), today), '4d late');
    expect(dueNote(task(TaskStatus.done), today), isNull);
    final tomorrow = task(
      TaskStatus.waiting,
    ).copyWith(dueDate: DateTime(2026, 10, 8, 9));
    expect(dueNote(tomorrow, today), 'tomorrow');
    expect(isGated(subtasks), isTrue);
    expect(isGated(const []), isFalse);
    expect(canTickSubtask(subtasks[1]), isTrue);
    expect(canTickSubtask(subtasks[2]), isFalse);
  });
}

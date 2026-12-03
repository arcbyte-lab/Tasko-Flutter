import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/screens/home_panel.dart';
import 'package:tasko/tasks/screens/home_view.dart';
import 'package:tasko/tasks/screens/task_detail_sheet.dart';
import 'package:tasko/tasks/tasks_api.dart';

import '../open_from_button.dart';

void main() {
  final now = DateTime(2026, 10, 7, 10);
  late FakeTasksApi api;

  /// Home on [tab], then opens [task] from the list. [seed] adds to the fake
  /// first.
  Future<void> open(
    WidgetTester tester,
    String tab,
    String task, {
    Future<void> Function(FakeTasksApi api)? seed,
    FakeTasksApi? fake,
  }) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    api = fake ?? FakeTasksApi(today: now);
    await seed?.call(api);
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
    // v2 home has no division or Private chip (0033): pick the tab directly.
    final cubit = tester.element(find.byType(HomePanel)).read<HomeCubit>();
    await cubit.selectTab(cubit.state.tabs.firstWhere((t) => t.name == tab));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(task),
      100,
      scrollable: find.descendant(
        of: find.byType(TaskList),
        matching: find.byType(Scrollable),
      ),
    );
    // Bring the row up, clear of the nav bar.
    await Scrollable.ensureVisible(
      tester.element(find.text(task)),
      alignment: 0.3,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(task));
    await tester.pumpAndSettle();
    // These tests cover the v1 sheet, which the v2 page opens from More
    // until B48 replaces it.
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
  }

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  testWidgets('a team task shows its rows, sub-tasks and discussion', (
    tester,
  ) async {
    await open(tester, 'tasko-web', 'Fix login redirect');
    expect(find.text('tasko-web'), findsWidgets);
    expect(
      find.text('TW-0041'),
      findsWidgets,
    ); // the list row's and the detail's
    for (final label in ['status', 'priority', 'due', 'assignee', 'proof']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('repeat'), findsNothing, reason: 'a project task');
    expect(find.text('in progress'), findsWidgets);
    expect(find.text('required'), findsOneWidget);
    expect(find.text('Sub tasks'), findsOneWidget);
    await tester.tap(find.text('Discussion'));
    await tester.pumpAndSettle();
    expect(
      find.text('Only happens on Safari for me. Chrome is fine.'),
      findsOneWidget,
    );

    await tester.tap(button('submit proof'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(button('send for review')).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField).last, 'not a link');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(button('send for review')).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField).last, 'https://x.dev/a.png');
    await tester.pump();
    await tester.tap(button('send for review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Brief'));
    await tester.pumpAndSettle();
    expect(find.text('https://x.dev/a.png'), findsOneWidget);
    expect(find.text('approve'), findsOneWidget); // Mira reviews tasko-web

    await tester.tap(find.byTooltip('Submitted proofs').last);
    await tester.pumpAndSettle();
    expect(find.text('Submitted proofs'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
  });

  testWidgets('a member who is not a lead sees the rule but cannot change it', (
    tester,
  ) async {
    await open(
      tester,
      'tech',
      'Renew SSL certificate',
      fake: _NotALead(today: now),
      seed: (api) async {
        final t = await api.createTask(
          FakeTasksApi.tech,
          name: 'Renew SSL certificate',
          priority: Priority.high,
          dueDate: DateTime(2026, 10, 14, 9),
          assigneeId: 1,
        );
        await api.updateTask(t.copyWith(repeat: () => const Repeat()));
      },
    );
    expect(find.text('every week'), findsOneWidget);
    await tester.tap(find.text('repeat'));
    await tester.pumpAndSettle();
    expect(find.text('stop repeating'), findsNothing, reason: 'read-only');
  });

  testWidgets('a workspace task repeats; the rule is saved and can stop', (
    tester,
  ) async {
    await open(
      tester,
      'tech',
      'Renew SSL certificate',
      seed: (api) => api.createTask(
        FakeTasksApi.tech,
        name: 'Renew SSL certificate',
        priority: Priority.high,
        dueDate: DateTime(2026, 10, 14, 9), // a Wednesday
        assigneeId: 1,
      ),
    );
    expect(find.text('does not repeat'), findsOneWidget);

    await tester.tap(find.text('repeat'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('every week on Wed at 09:00'),
      findsOneWidget,
      reason: 'starts on the due weekday',
    );
    await tester.tap(find.bySemanticsLabel('Mon'));
    await tester.tap(find.text('after'));
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'done'));
    await tester.pumpAndSettle();
    expect(find.text('every week on Mon and Wed, 10 times'), findsOneWidget);
    final saved = (await api.tasksFor(FakeTasksApi.tech)).single.repeat!;
    expect((saved.unit, saved.count), (RepeatUnit.week, 10));
    expect(saved.weekdays, [1, 3]);

    await tester.tap(find.text('repeat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('stop repeating'));
    await tester.pumpAndSettle();
    expect(find.text('does not repeat'), findsOneWidget);
  });

  testWidgets('a personal task: no team rows; start, then done', (
    tester,
  ) async {
    // Private lives on My Workbench, which comes back in B42.
    api = FakeTasksApi(today: now);
    final task = (await api.tasksFor(
      TaskTab.private,
    )).firstWhere((t) => t.name == 'Buy domain');
    await openFromButton(
      tester,
      (context) =>
          showTaskDetailSheet(context, api: api, task: task, today: now),
    );
    expect(find.text('assignee'), findsNothing);
    expect(find.text('proof'), findsNothing);
    expect(find.text('Discussion'), findsNothing);
    expect(find.text('Sub tasks'), findsOneWidget);

    await tester.tap(button('start working'));
    await tester.pumpAndSettle();
    await tester.tap(button('mark done'));
    await tester.pumpAndSettle();
    expect(find.textContaining('done · '), findsOneWidget);
  });

  testWidgets('a reviewer rejects with a reason', (tester) async {
    await open(tester, 'tasko-web', 'Review PR #42');
    await tester.tap(button('reject'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(button('reject').last).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField).last, 'Tests are missing');
    await tester.pump();
    await tester.tap(button('reject').last);
    await tester.pumpAndSettle();
    expect(api.reviews.single.$3, 'Tests are missing');
    expect(find.text('approve'), findsNothing); // back in progress
  });

  testWidgets('edit mode: the title is read-only until the pencil', (
    tester,
  ) async {
    await open(tester, 'tasko-web', 'Deploy staging');
    expect(
      tester
          .widget<TextField>(
            find
                .descendant(
                  of: find.byType(TaskDetailView),
                  matching: find.byType(TextField),
                )
                .first,
          )
          .readOnly,
      isTrue,
    );
    await tester.tap(find.byTooltip('Edit').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find
                .descendant(
                  of: find.byType(TaskDetailView),
                  matching: find.byType(TextField),
                )
                .first,
          )
          .readOnly,
      isFalse,
    );
    expect(button('save'), findsOneWidget);
  });

  testWidgets('edit mode: save sends the new title', (tester) async {
    await open(tester, 'tasko-web', 'Deploy staging');
    await tester.tap(find.byTooltip('Edit').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(TaskDetailView),
            matching: find.byType(TextField),
          )
          .first,
      'Deploy prod',
    );
    await tester.tap(button('save'));
    await tester.pumpAndSettle();
    expect(button('save'), findsNothing);
    expect(find.text('Deploy prod'), findsOneWidget);
  });

  testWidgets('edit mode: cancel drops the change', (tester) async {
    await open(tester, 'tasko-web', 'Deploy staging');
    await tester.tap(find.byTooltip('Edit').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(TaskDetailView),
            matching: find.byType(TextField),
          )
          .first,
      'Deploy prod',
    );
    await tester.tap(button('cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Deploy prod'), findsNothing);
    expect(find.text('Deploy staging'), findsWidgets);
  });

  testWidgets('a member asks for an extension from the quick actions', (
    tester,
  ) async {
    await open(tester, 'tasko-app', 'Set up CI');
    await tester.tap(find.byTooltip('Request extension').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('pick a date'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Due 12'));
    await tester.tap(button('Done').last);
    await tester.pumpAndSettle();
    // keeps the current due time
    expect(find.text('Oct 12, 00:00'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Waiting on access');
    await tester.pump();
    await tester.tap(button('send request'));
    await tester.pumpAndSettle();
    expect(api.extensionRequests.single.$2, DateTime(2026, 10, 12));
    expect(find.text('extension requested'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    // the date shows as pending and the button stays but is greyed out
    expect(find.text('Oct 12 pending'), findsOneWidget);
    await tester.tap(find.byTooltip('Extension pending').last);
    await tester.pumpAndSettle();
    expect(find.text('pick a date'), findsNothing);
    expect(api.extensionRequests, hasLength(1));
  });

  testWidgets('the creator archives from the quick actions after a confirm', (
    tester,
  ) async {
    await open(
      tester,
      'tech',
      'Renew SSL certificate',
      seed: (api) => api.createTask(
        FakeTasksApi.tech,
        name: 'Renew SSL certificate',
        priority: Priority.high,
        assigneeId: 1,
      ),
    );
    await tester.tap(find.byTooltip('Archive task'));
    await tester.pumpAndSettle();
    expect(find.text('Archive this task?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.archived, isEmpty);

    await tester.tap(find.byTooltip('Archive task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(api.archived, hasLength(1));
    expect(find.text('Renew SSL certificate'), findsNothing);
  });
}

/// Mira as a plain member of tech: Task Detail says she can't repeat.
class _NotALead extends FakeTasksApi {
  _NotALead({required super.today});

  @override
  Future<TaskDetail> detail(Task task) async {
    final d = await super.detail(task);
    return TaskDetail(
      tab: d.tab,
      subtasks: d.subtasks,
      comments: d.comments,
      assignee: d.assignee,
      proof: d.proof,
      canReview: d.canReview,
      canArchive: d.canArchive,
      canRequestExtension: d.canRequestExtension,
    );
  }
}

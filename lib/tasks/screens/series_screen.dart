import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../../core/toast.dart';
import '../http_tasks_api.dart' show ApiException;
import '../models.dart';
import '../series_cubit.dart';
import '../task_rules.dart';
import '../tasks_api.dart';
import 'repeat_screen.dart';
import 'repeating_screen.dart' show Avatar, dayLabel;
import 'task_detail_page.dart';

/// Pushes the history of [series] (arcbyte decisions 0012, 0013, hifi H8).
/// Completes when the user goes back, or after the repeat is stopped or
/// deleted.
Future<void> openSeries(
  BuildContext context, {
  required TasksApi api,
  required RepeatingSeries series,
  required List<Member> members,
  required DateTime today,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => BlocProvider(
      create: (_) => SeriesCubit(api, series.task.seriesId!)..load(),
      child: V1Screen(
        _SeriesPanel(api: api, series: series, members: members, today: today),
      ),
    ),
  ),
);

/// The series menu: edit repeat, stop repeating, delete. An ended repeat
/// offers only delete.
enum SeriesAction { edit, stop, delete }

class _SeriesPanel extends StatelessWidget {
  const _SeriesPanel({
    required this.api,
    required this.series,
    required this.members,
    required this.today,
  });

  final TasksApi api;
  final RepeatingSeries series;
  final List<Member> members;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SeriesCubit>();
    final task = series.task;
    return BlocBuilder<SeriesCubit, List<Occurrence>?>(
      builder: (context, history) => SeriesView(
        // The list's copy until the history loads, then the live one.
        task: cubit.open ?? task,
        rule: cubit.open?.repeat ?? series.rule,
        ended: series.ended,
        history: history,
        members: members,
        today: today,
        onOpen: (t) async {
          await openTaskDetail(
            context,
            api: api,
            task: t,
            today: today,
            from: 'REPEATING',
          );
          await cubit.load();
        },
        onAction: (action) async {
          switch (action) {
            case SeriesAction.edit:
              final open = cubit.open ?? task;
              final v = await openRepeatScreen(
                context,
                initial: open.repeat,
                due: open.dueDate!,
              );
              if (v == null) return;
              await cubit.setRepeat(v.$1);
              if (v.$1 == null && context.mounted) Navigator.pop(context);
            case SeriesAction.stop:
              await cubit.setRepeat(null);
              if (context.mounted) Navigator.pop(context);
            case SeriesAction.delete:
              final open = series.ended ? null : (cubit.open ?? task);
              if (!await _confirmDelete(context, open, today)) return;
              try {
                await cubit.delete();
                if (context.mounted) Navigator.pop(context);
              } on ApiException catch (e) {
                if (context.mounted) showToast(context, e.message);
              }
          }
        },
      ),
    );
  }
}

/// [open] is the live repeat's open task, deleted with it; null when ended.
Future<bool> _confirmDelete(BuildContext context, Task? open, DateTime today) =>
    showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: V1Colors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'delete this repeating task?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text(
                open == null
                    ? 'it leaves this list. its tasks stay in the tab.'
                    : 'the open task, due ${dayLabel(open.dueDate!, today)}, '
                          'is deleted. finished tasks stay in the tab.',
                style: const TextStyle(
                  fontSize: 15,
                  color: V1Colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: V1Colors.destructive,
                      ),
                      child: const Text('delete'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).then((v) => v ?? false);

/// The rule, then every occurrence, newest first: its due date, assignee,
/// and status while open or how it went once done.
class SeriesView extends StatelessWidget {
  const SeriesView({
    super.key,
    required this.task,
    required this.rule,
    this.ended = false,
    required this.history,
    required this.members,
    required this.today,
    required this.onOpen,
    required this.onAction,
  });

  /// The latest occurrence: the open one while live.
  final Task task;
  final Repeat rule;

  /// Stopped or ran out (decision 0013): only delete is left.
  final bool ended;

  /// Null while loading.
  final List<Occurrence>? history;
  final List<Member> members;
  final DateTime today;
  final ValueChanged<Task> onOpen;
  final ValueChanged<SeriesAction> onAction;

  @override
  Widget build(BuildContext context) {
    final list = history;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: V1Colors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: V1Colors.foreground,
        titleSpacing: 0,
        title: Text(
          task.name,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        shape: const Border(bottom: BorderSide(color: V1Colors.border)),
        actions: [
          PopupMenuButton<SeriesAction>(
            tooltip: 'Repeat options',
            position: PopupMenuPosition.under,
            color: V1Colors.background,
            onSelected: onAction,
            icon: const Icon(Icons.more_vert, color: V1Colors.mutedForeground),
            itemBuilder: (_) => [
              for (final (a, label) in [
                if (!ended) ...[
                  (SeriesAction.edit, 'edit repeat'),
                  (SeriesAction.stop, 'stop repeating'),
                ],
                (SeriesAction.delete, 'delete'),
              ])
                PopupMenuItem(
                  value: a,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      color: a == SeriesAction.delete
                          ? V1Colors.destructive
                          : V1Colors.foreground,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(15, 16, 15, 16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: V1Colors.muted,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.repeat,
                  size: 16,
                  color: V1Colors.mutedForeground,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ended
                        ? 'ended. it created a new task '
                              '${repeatSummary(rule, today)}, when each was '
                              'done.'
                        : 'creates a new task ${repeatSummary(rule, today)}, '
                              'when this task is done.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: V1Colors.mutedForeground,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'OCCURRENCES',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.5,
              color: Color(0x806B7280),
            ),
          ),
          if (list == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            for (final o in list)
              _OccurrenceRow(
                occurrence: o,
                assignee: members
                    .where((m) => m.user.id == o.task.assigneeId)
                    .firstOrNull
                    ?.user,
                today: today,
                onTap: () => onOpen(o.task),
              ),
        ],
      ),
    );
  }
}

/// "late · 2 days"; "late" when it slipped by hours, not days.
String lateLabel(DateTime finished, DateTime due) {
  final days = dateOnly(finished).difference(dateOnly(due)).inDays;
  return days < 1 ? 'late' : 'late · $days ${days == 1 ? 'day' : 'days'}';
}

class _OccurrenceRow extends StatelessWidget {
  const _OccurrenceRow({
    required this.occurrence,
    required this.assignee,
    required this.today,
    required this.onTap,
  });

  final Occurrence occurrence;
  final User? assignee;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = occurrence.task;
    final onTime = occurrence.onTime;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: V1Colors.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (t.code != null) ...[
                        Text(
                          t.code!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: V1Colors.mutedForeground,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        dayLabel(t.dueDate!, today),
                        style: const TextStyle(fontSize: 15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (assignee != null) ...[
                        Avatar(assignee!),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          assignee?.name ?? 'no assignee',
                          style: const TextStyle(
                            fontSize: 12,
                            color: V1Colors.mutedForeground,
                          ),
                        ),
                      ),
                      if (onTime == null)
                        StatusPill(t.status)
                      else
                        Text(
                          onTime
                              ? 'on time'
                              : lateLabel(occurrence.finishedAt!, t.dueDate!),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: onTime
                                ? V1Colors.mutedForeground
                                : V1Colors.destructive,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Kept in place when absent, so the results line up.
            Opacity(
              opacity: occurrence.proofUrl == null ? 0 : 1,
              child: const Icon(
                Icons.link,
                size: 16,
                color: V1Colors.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A task's status as a pill, in the H4 colours.
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final TaskStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      TaskStatus.inProgress => (V1Colors.accent, V1Colors.accentForeground),
      TaskStatus.review => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      TaskStatus.done => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
      TaskStatus.todo ||
      TaskStatus.waiting => (V1Colors.secondary, V1Colors.secondaryForeground),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(status.label, style: TextStyle(fontSize: 13, color: fg)),
    );
  }
}

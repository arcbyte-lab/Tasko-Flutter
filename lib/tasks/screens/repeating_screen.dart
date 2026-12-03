import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../models.dart';
import '../repeating_cubit.dart';
import '../task_rules.dart';
import '../tasks_api.dart';

/// Pushes [tab]'s repeating view (arcbyte decision 0012, hifi H8).
/// [onNew] creates a repeating task; [onOpen] shows one series. The list
/// reloads after either. Completes when the user goes back.
Future<void> openRepeating(
  BuildContext context, {
  required TaskTab tab,
  required List<Member> members,
  required DateTime today,
  required Future<void> Function(BuildContext context) onNew,
  Future<void> Function(BuildContext context, RepeatingSeries series)? onOpen,
}) {
  final api = context.read<TasksApi>();
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BlocProvider(
        create: (_) => RepeatingCubit(api, tab)..load(),
        child: Builder(
          builder: (context) {
            final cubit = context.read<RepeatingCubit>();
            // v1 until Recurring (F8) replaces it.
            return BlocBuilder<RepeatingCubit, List<RepeatingSeries>?>(
              builder: (context, series) => V1Screen(
                RepeatingView(
                  tab: tab,
                  series: series,
                  members: members,
                  today: today,
                  onNew: () async {
                    await onNew(context);
                    await cubit.load();
                  },
                  onOpen: onOpen == null
                      ? null
                      : (series) async {
                          await onOpen(context, series);
                          await cubit.load();
                        },
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

/// The repeating tasks, live ones soonest first, then ended ones: name, rule
/// and next due date (or "ended"), the assignee, and a dot per recent
/// occurrence, oldest on the left.
class RepeatingView extends StatelessWidget {
  const RepeatingView({
    super.key,
    required this.tab,
    required this.series,
    required this.members,
    required this.today,
    required this.onNew,
    this.onOpen,
  });

  final TaskTab tab;

  /// Null while loading.
  final List<RepeatingSeries>? series;
  final List<Member> members;
  final DateTime today;
  final VoidCallback onNew;
  final ValueChanged<RepeatingSeries>? onOpen;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: V1Colors.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: V1Colors.foreground,
      titleSpacing: 0,
      title: Text(
        '${tab.name} repeating',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
      shape: const Border(bottom: BorderSide(color: V1Colors.border)),
      actions: [
        TextButton(
          onPressed: onNew,
          style: TextButton.styleFrom(textStyle: const TextStyle(fontSize: 15)),
          child: const Text('+ new'),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: switch (series) {
      null => const Center(child: CircularProgressIndicator()),
      [] => const _Empty(),
      final list => ListView(
        children: [
          for (final s in list)
            _SeriesRow(
              series: s,
              assignee: members
                  .where((m) => m.user.id == s.task.assigneeId)
                  .firstOrNull
                  ?.user,
              today: today,
              onTap: onOpen == null ? null : () => onOpen!(s),
            ),
        ],
      ),
    },
  );
}

/// "Mon, Oct 12".
String dayLabel(DateTime d, DateTime now) =>
    '${weekdayShort[d.weekday - 1]}, ${shortDate(d, now)}';

class _SeriesRow extends StatelessWidget {
  const _SeriesRow({
    required this.series,
    required this.assignee,
    required this.today,
    this.onTap,
  });

  final RepeatingSeries series;
  final User? assignee;
  final DateTime today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = series.task;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: V1Colors.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.name,
                    style: TextStyle(
                      fontSize: 15,
                      color: series.ended ? V1Colors.mutedForeground : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    // An ended one stays until a lead deletes it (0013).
                    '${repeatSummary(series.rule, today)} · '
                    '${series.ended ? 'ended' : 'next ${dayLabel(t.dueDate!, today)}'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: V1Colors.mutedForeground,
                    ),
                  ),
                  if (series.recent.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        // Oldest on the left, so the row reads as a timeline.
                        for (final onTime in series.recent.reversed)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Semantics(
                              label: onTime ? 'on time' : 'late',
                              child: CircleAvatar(
                                radius: 4,
                                backgroundColor: onTime
                                    ? V1Colors.primary
                                    : V1Colors.destructive,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (assignee != null) Avatar(assignee!, radius: 12),
          ],
        ),
      ),
    );
  }
}

/// A user's initial in a circle.
class Avatar extends StatelessWidget {
  const Avatar(this.user, {super.key, this.radius = 10});

  final User user;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: V1Colors.accent,
    child: Text(
      user.name[0].toUpperCase(),
      style: TextStyle(
        fontSize: radius - 1,
        fontWeight: FontWeight.w600,
        color: V1Colors.accentForeground,
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.only(bottom: 120),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.repeat, size: 40, color: V1Colors.controlBorder),
          SizedBox(height: 12),
          Text(
            'no repeating tasks yet',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
          SizedBox(height: 4),
          Text(
            'tap + new to set one up',
            style: TextStyle(fontSize: 13, color: V1Colors.mutedForeground),
          ),
        ],
      ),
    ),
  );
}

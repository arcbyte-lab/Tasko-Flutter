import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../widgets/loading.dart';
import '../../widgets/user_avatar.dart';
import '../models.dart';
import '../recurring_cubits.dart';
import '../recurring_rules.dart';
import '../tasks_api.dart';
import '../widgets/create_menu.dart';
import '../widgets/task_badges.dart';
import 'create_task_sheet.dart';
import 'recurring_detail_page.dart';

/// The Recurring tab (F8, frame `recurring ! setup-list ! schedule-rows`):
/// the viewer's division's recurring tasks. Every member reads the list; a
/// lead gets New Recurring Task in the create ring (0012; owner, 2026-12-07).
/// The viewer is in one division (0039).
class RecurringTab extends StatefulWidget {
  const RecurringTab({super.key, this.now});

  /// For tests; the clock otherwise.
  final DateTime? now;

  @override
  State<RecurringTab> createState() => _RecurringTabState();
}

class _RecurringTabState extends State<RecurringTab> {
  late final Future<({TaskTab? division, User me})> _who = _load();

  Future<({TaskTab? division, User me})> _load() async {
    final api = context.read<TasksApi>();
    final (tabs, me) = (await api.myTabs(), await api.me());
    return (
      division: tabs.where((t) => t.kind == TabKind.division).firstOrNull,
      me: me,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ColoredBox(
      color: c.surfaceBase,
      child: SafeArea(
        bottom: false,
        child: FutureBuilder(
          future: _who,
          builder: (context, snap) {
            final who = snap.data;
            final division = who?.division;
            if (who == null) {
              return snap.hasError
                  ? const _Page(
                      body: Center(child: Text("Couldn't load your division")),
                    )
                  : const _Page(body: _Skeleton());
            }
            if (division == null) {
              return const _Page(
                body: _Empty('You are in no division, so no recurring tasks'),
              );
            }
            return BlocProvider(
              create: (_) =>
                  RecurringListCubit(context.read<TasksApi>(), division)
                    ..load(),
              child: _List(
                division: division,
                me: who.me,
                now: widget.now ?? DateTime.now(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.division, required this.me, required this.now});

  final TaskTab division;
  final User me;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RecurringListCubit>();
    final c = AppColors.of(context);
    return BlocBuilder<RecurringListCubit, RecurringListState>(
      builder: (context, state) {
        final list = state.list;
        return _Page(
          division: division,
          actions: [
            if (list?.canManage ?? false)
              (
                icon: Icons.repeat,
                label: 'New Recurring Task',
                onTap: () async {
                  await showCreateTaskSheet(
                    context,
                    api: context.read<TasksApi>(),
                    tab: division,
                    today: now,
                    repeat: Repeat(weekdays: [now.weekday]),
                  );
                  await cubit.load();
                },
              ),
          ],
          body: switch (list) {
            _ when state.failed => Align(
              alignment: Alignment.topCenter,
              child: RetryBanner(
                message: "Couldn't load recurring tasks",
                onRetry: cubit.retry,
              ),
            ),
            null => const _Skeleton(),
            (schedules: [], canManage: _) => _Empty(
              list.canManage
                  ? 'No recurring tasks yet. Make one with the + button.'
                  : 'No recurring tasks yet',
            ),
            (schedules: final schedules, canManage: _) => RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(15, 8, 15, 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 10),
                    child: Text(
                      state.counts,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.5,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                  for (final s in schedules)
                    ScheduleRow(
                      s,
                      now: now,
                      mine: s.assigneeId == me.id,
                      onTap: () async {
                        await openRecurringDetail(
                          context,
                          api: context.read<TasksApi>(),
                          id: s.id,
                          place: division.name,
                          today: now,
                        );
                        await cubit.load();
                      },
                    ),
                ],
              ),
            ),
          },
        );
      },
    );
  }
}

/// One schedule (frame `series-row`): the assignee's avatar, the name and
/// its line, then its task count and state. An ended one is drawn at half.
class ScheduleRow extends StatelessWidget {
  const ScheduleRow(
    this.schedule, {
    super.key,
    required this.now,
    this.mine = false,
    this.onTap,
  });

  final RecurringTask schedule;
  final DateTime now;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = schedule;
    final muted = TextStyle(fontSize: 12, color: c.textMuted);
    return Opacity(
      opacity: s.status == RecurringStatus.ended ? 0.5 : 1,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              UserAvatar(
                s.assigneeId == null
                    ? null
                    : User(id: s.assigneeId!, name: s.assigneeName ?? '?'),
                mine: mine,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, color: c.textDefault),
                    ),
                    Text(
                      scheduleLine(s, now),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 6,
                children: [
                  Text(scheduleCount(s), style: muted),
                  RecurringBadge(s.status),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The top bar (the create ring, for a lead), "Recurring", and the
/// division's pill ("@tech"), as `top bar ! context-strip` draws them.
class _Page extends StatelessWidget {
  const _Page({this.division, this.actions = const [], required this.body});

  final TaskTab? division;
  final List<CreateAction> actions;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final d = division;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 60,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 8, 15, 14),
            child: Align(
              alignment: Alignment.centerRight,
              child: actions.isEmpty ? null : CreateRing(actions: actions),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 18, 15, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Recurring',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -1,
                  color: c.textStrong,
                ),
              ),
              if (d != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: ShapeDecoration(
                    shape: StadiumBorder(
                      side: BorderSide(color: c.borderDefault),
                    ),
                  ),
                  child: Text(
                    '@${d.name}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: c.textStrong,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(15, 14, 15, 0),
    child: Column(
      spacing: 16,
      children: [
        SkeletonBox(height: 42),
        SkeletonBox(height: 42),
        SkeletonBox(height: 42),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(15, 24, 15, 0),
    child: Text(
      message,
      style: TextStyle(fontSize: 14, color: AppColors.of(context).textMuted),
    ),
  );
}

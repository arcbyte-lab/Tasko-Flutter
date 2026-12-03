import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../account/appearance_page.dart' show BackPill;
import '../../core/theme/app_colors.dart';
import '../discussion_cubit.dart';
import '../home_cubit.dart';
import '../models.dart';
import '../task_rules.dart';
import '../tasks_api.dart';
import '../widgets/comment_row.dart';
import 'task_detail_page.dart';

/// The Discussion tab of the app shell (B32). It loads the list each time
/// the tab opens.
class DiscussionTab extends StatelessWidget {
  const DiscussionTab({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<TasksApi>();
    final state = context.watch<HomeCubit>().state;
    final me = state.user;
    if (me == null) return const Center(child: CircularProgressIndicator());
    return BlocProvider(
      create: (_) => DiscussionListCubit(api)..load(),
      child: BlocBuilder<DiscussionListCubit, DiscussionList?>(
        builder: (context, list) => DiscussionListView(
          list: list,
          me: me,
          now: DateTime.now(),
          onSearch: context.read<DiscussionListCubit>().load,
          onOpen: (d) async {
            final cubit = context.read<DiscussionListCubit>();
            final task = await api.task(d.taskId);
            if (!context.mounted) return;
            await openConversation(
              context,
              api: api,
              task: task,
              place: d.tabName,
              today: state.today,
            );
            await cubit.load();
          },
        ),
      ),
    );
  }
}

/// The list (frame `discussion ! default`), drawn from plain state.
class DiscussionListView extends StatelessWidget {
  const DiscussionListView({
    super.key,
    required this.list,
    required this.me,
    required this.now,
    required this.onSearch,
    required this.onOpen,
  });

  /// Null while loading.
  final DiscussionList? list;
  final User me;
  final DateTime now;
  final ValueChanged<String> onSearch;
  final ValueChanged<Discussion> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l = list;
    return ColoredBox(
      color: c.surfaceBase,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 78, 15, 12),
              child: Text(
                'Discussion',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -1,
                  color: c.textStrong,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 4, 15, 8),
              child: SizedBox(
                height: 32,
                child: TextField(
                  onChanged: onSearch,
                  style: TextStyle(fontSize: 14, color: c.textStrong),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: c.surfaceRaised,
                    contentPadding: EdgeInsets.zero,
                    hintText: 'Search by task name or code',
                    hintStyle: TextStyle(color: c.textSubtle),
                    prefixIcon: Icon(Icons.search, color: c.iconDefault),
                    prefixIconConstraints: const BoxConstraints(minWidth: 32),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(100)),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: switch (l) {
                null => const Center(child: CircularProgressIndicator()),
                DiscussionList(discussions: []) => Center(
                  child: Text(
                    'no discussions yet',
                    style: TextStyle(fontSize: 15, color: c.textMuted),
                  ),
                ),
                _ => ListView(
                  padding: const EdgeInsets.fromLTRB(15, 8, 15, 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 6, 0, 10),
                      child: Text(
                        l.unread > 0
                            ? '${l.unread} UNREAD'
                            : '${l.discussions.length} DISCUSSIONS',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                          color: c.textMuted,
                        ),
                      ),
                    ),
                    for (final d in l.discussions)
                      _Row(d, me: me, now: now, onTap: () => onOpen(d)),
                  ],
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
    this.d, {
    required this.me,
    required this.now,
    required this.onTap,
  });

  final Discussion d;
  final User me;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final unread = d.unread > 0;
    final mine = d.lastAuthor.id == me.id;
    final text = d.lastBody.isEmpty ? 'sent an attachment' : d.lastBody;
    return Material(
      // The frame's #1C1C1C: a step from the page towards raised.
      color: unread
          ? Color.lerp(c.surfaceBase, c.surfaceRaised, 0.47)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Initial(d.lastAuthor, me: mine),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                        color: unread ? c.textStrong : c.textDefault,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${mine ? 'You' : d.lastAuthor.name}: $text',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.textDefault),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [?d.code, relativeTime(d.lastAt, now)].join(' · '),
                      style: TextStyle(fontSize: 12, color: c.textSubtle),
                    ),
                  ],
                ),
              ),
              if (unread) ...[
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    key: const Key('unread-dot'),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: c.actionDanger,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The list's 32px initial: blue for the viewer, a colour per person
/// otherwise, as drawn.
class _Initial extends StatelessWidget {
  const _Initial(this.user, {required this.me});

  final User user;
  final bool me;

  // The frame's avatar fills. They sit under white text in both themes.
  static const _colors = [
    Color(0xFF059669),
    Color(0xFF7C3AED),
    Color(0xFFD97706),
    Color(0xFFDB2777),
    Color(0xFF0891B2),
  ];

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 16,
    backgroundColor: me
        ? const Color(0xFF2563EB)
        : _colors[user.id % _colors.length],
    child: Text(
      user.name.characters.first.toUpperCase(),
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
    ),
  );
}

/// Pushes one conversation, over the nav bar. Opening it marks it read.
/// [place] is the task's project or division, for the pill.
Future<void> openConversation(
  BuildContext context, {
  required TasksApi api,
  required Task task,
  required String place,
  required DateTime today,
}) async {
  final cubit = ConversationCubit(api, task)..load();
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: BlocBuilder<ConversationCubit, ConversationState>(
          builder: (context, state) => ConversationView(
            task: task,
            place: place,
            state: state,
            now: DateTime.now(),
            onSend: cubit.send,
            onOpenTask: () => openTaskDetail(
              context,
              api: api,
              task: task,
              today: today,
              from: 'DISCUSSION',
            ),
          ),
        ),
      ),
    ),
  );
  await cubit.close();
}

/// A task's comments as comment rows (frame `discussion ! conversation`):
/// newest at the bottom, by the composer. Tapping the task name opens its
/// detail.
class ConversationView extends StatefulWidget {
  const ConversationView({
    super.key,
    required this.task,
    required this.place,
    required this.state,
    required this.now,
    required this.onSend,
    this.onAttach,
    required this.onOpenTask,
  });

  final Task task;
  final String place;
  final ConversationState state;
  final DateTime now;
  final Future<void> Function(String text) onSend;

  /// Null shows attach muted: photos in comments wait on the owner's call
  /// at the end of phase 2.
  final VoidCallback? onAttach;
  final VoidCallback onOpenTask;

  @override
  State<ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<ConversationView> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _field.text;
    _field.clear();
    await widget.onSend(text);
  }

  String _day(DateTime d) {
    final today = dateOnly(widget.now);
    final day = dateOnly(d);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return shortDate(day, today);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final me = widget.state.me;
    final items = <Widget>[
      Center(
        child: Text(
          'Start of conversation',
          style: TextStyle(fontSize: 12, color: c.textSubtle),
        ),
      ),
    ];
    DateTime? last;
    for (final comment in widget.state.comments) {
      final day = dateOnly(comment.createdAt);
      if (last != day) {
        items.add(_DatePill(_day(comment.createdAt)));
        last = day;
      }
      items.add(CommentRow(comment, mine: comment.author.id == me?.id));
    }

    return Scaffold(
      backgroundColor: c.surfaceBase,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 8, 15, 14),
              child: BackPill(
                () => Navigator.of(context).pop(),
                label: 'DISCUSSION',
              ),
            ),
            InkWell(
              onTap: widget.onOpenTask,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 8, 15, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.task.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -1,
                        color: c.textStrong,
                      ),
                    ),
                    Row(
                      children: [
                        if (widget.task.code case final code?) ...[
                          Text(
                            code,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: c.textStrong,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: ShapeDecoration(
                            shape: StadiumBorder(
                              side: BorderSide(color: c.borderDefault),
                            ),
                          ),
                          child: Text(
                            widget.place,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: c.textStrong,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: widget.state.loading
                  ? const Center(child: CircularProgressIndicator())
                  // Newest at the bottom, where the field is.
                  : ListView.separated(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(15, 16, 15, 16),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, i) => items[items.length - 1 - i],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 0, 15, 12),
              child: Container(
                padding: const EdgeInsets.fromLTRB(4, 6, 6, 6),
                decoration: BoxDecoration(
                  color: c.surfaceRaised,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: widget.onAttach,
                      tooltip: 'Attach',
                      icon: Icon(
                        Icons.attach_file,
                        color: widget.onAttach == null
                            ? c.textDisabled
                            : c.iconDefault,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _field,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        style: TextStyle(fontSize: 15, color: c.textStrong),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: 'Write a comment…',
                          hintStyle: TextStyle(color: c.textSubtle),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _send,
                      tooltip: 'Send',
                      style: IconButton.styleFrom(
                        backgroundColor: c.actionPrimary,
                        fixedSize: const Size(36, 36),
                        minimumSize: const Size(36, 36),
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        Icons.send_outlined,
                        size: 20,
                        color: c.textOnColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Nov 5" in a raised pill, between days.
class _DatePill extends StatelessWidget {
  const _DatePill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: ShapeDecoration(
          color: c.surfaceRaised,
          shape: const StadiumBorder(),
        ),
        child: Text(text, style: TextStyle(fontSize: 12, color: c.textMuted)),
      ),
    );
  }
}

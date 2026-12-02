import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/toast.dart';
import '../create_task_cubit.dart';
import '../models.dart';
import '../task_rules.dart';
import '../tasks_api.dart';
import '../widgets/pickers.dart';
import '../widgets/task_badges.dart';
import 'repeat_screen.dart';

/// Opens the create sheet for [tab]. Resolves to the new task, or null when
/// the sheet is dismissed. Given [tabs] (from "my tasks", decision 0017), a
/// chip lets the user pick which of them it goes in.
Future<Task?> showCreateTaskSheet(
  BuildContext context, {
  required TasksApi api,
  required TaskTab tab,
  required DateTime today,
  List<TaskTab>? tabs,
}) => showModalBottomSheet<Task>(
  context: context,
  isScrollControlled: true,
  // Keeps a tall sheet (keyboard up) clear of the status bar.
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: sheetFill(context),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
  ),
  builder: (_) => BlocProvider(
    create: (_) => CreateTaskCubit(api, tab)..load(),
    child: _CreateTaskPanel(today: today, tabs: tabs),
  ),
);

/// Wires [CreateTaskForm] to the cubit and opens the pickers.
class _CreateTaskPanel extends StatelessWidget {
  const _CreateTaskPanel({required this.today, this.tabs});

  final DateTime today;
  final List<TaskTab>? tabs;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CreateTaskCubit>();
    return BlocBuilder<CreateTaskCubit, CreateTaskState>(
      builder: (context, state) => CreateTaskForm(
        state: state,
        today: today,
        isTeam: cubit.isTeam,
        canRepeat: canManageRepeats(cubit.tab),
        onTab: tabs == null
            ? null
            : () async {
                final v = await showPicker<TaskTab>(
                  context,
                  TabPicker(tabs: tabs!, initial: cubit.tab),
                );
                if (v != null) cubit.setTab(v);
              },
        onName: cubit.setName,
        onNote: cubit.setNote,
        onDueDate: () async {
          final v = await showPicker<DateTime>(
            context,
            DueDatePicker(initial: state.dueDate, today: today),
          );
          if (v != null) cubit.setDueDate(v);
        },
        onPriority: () async {
          final v = await showPicker<Priority>(
            context,
            PriorityPicker(initial: state.priority),
          );
          if (v != null) cubit.setPriority(v);
        },
        onAssignee: () async {
          final v = await showPicker<Member>(
            context,
            AssigneePicker(members: state.members, initial: state.assignee),
          );
          if (v != null) cubit.setAssignee(v);
        },
        onRepeat: () async {
          // Until a due date is picked, the rule starts from today.
          final v = await openRepeatScreen(
            context,
            initial: state.repeat,
            due: state.dueDate ?? today,
          );
          if (v != null) cubit.setRepeat(v.$1);
        },
        // The proof rule is saved from A29 on (phase 4, decision 0030).
        onProof: () => showToast(context, 'Proof types come with phase 4'),
        onDone: () async {
          final task = await cubit.submit();
          if (task != null && context.mounted) Navigator.pop(context, task);
        },
      ),
    );
  }
}

/// The v2 create sheet (B43, frames `home ! create-task-sheet ! private /
/// division / project`): where it goes, the title and note, what is picked
/// so far, then the icon row and Done. Private gets the calendar and flag
/// only; a team task adds the assignee and proof; a division lead also gets
/// repeat (0012). Until phase 6 (B56) repeat sets the rule on the task.
class CreateTaskForm extends StatelessWidget {
  const CreateTaskForm({
    super.key,
    required this.state,
    required this.today,
    required this.isTeam,
    this.canRepeat = false,
    this.onTab,
    required this.onName,
    required this.onNote,
    required this.onDueDate,
    required this.onPriority,
    required this.onAssignee,
    required this.onProof,
    this.onRepeat,
    required this.onDone,
  });

  final CreateTaskState state;
  final DateTime today;
  final bool isTeam;
  final bool canRepeat;

  /// Picks the tab; null shows where it goes without a picker.
  final VoidCallback? onTab;
  final ValueChanged<String> onName;
  final ValueChanged<String> onNote;
  final VoidCallback onDueDate;
  final VoidCallback onPriority;
  final VoidCallback onAssignee;
  final VoidCallback onProof;
  final VoidCallback? onRepeat;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final due = state.dueDate;
    final assignee = state.assignee;
    final isMe = assignee != null && assignee == state.members.firstOrNull;
    final place = state.tab.kind == TabKind.private
        ? 'Private'
        : state.tab.name;
    // What is picked so far: the frame's icons carry no text.
    final picked = [
      if (due != null)
        '${shortDate(due, today)}, ${formatTime(TimeOfDay.fromDateTime(due))}',
      if (state.repeat case final r?) repeatSummary(r, today),
      PriorityBadge.label(state.priority),
      if (isTeam && assignee != null) isMe ? 'Me' : assignee.user.name,
    ].join(' · ');

    Widget icon(
      IconData i,
      String tooltip,
      VoidCallback? onTap, {
      bool set = false,
    }) => IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(i, size: 22, color: set ? c.actionPrimary : c.iconDefault),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        15,
        0,
        15,
        8 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onTab,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.actionPrimary),
                    ),
                  ),
                  if (onTab != null)
                    Icon(
                      Icons.expand_more,
                      size: 20,
                      color: c.actionPrimary,
                      semanticLabel: 'Choose where',
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              autofocus: true,
              onChanged: onName,
              textInputAction: TextInputAction.next,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: c.textStrong,
              ),
              decoration: InputDecoration.collapsed(
                hintText: 'New task',
                hintStyle: TextStyle(color: c.textMuted),
              ),
            ),
            const SizedBox(height: 4),
            TextField(
              onChanged: onNote,
              minLines: 1,
              maxLines: 4,
              style: TextStyle(fontSize: 15, color: c.textDefault),
              decoration: InputDecoration.collapsed(
                hintText: 'Add note',
                hintStyle: TextStyle(color: c.textMuted),
              ),
            ),
            const SizedBox(height: 12),
            Text(picked, style: TextStyle(fontSize: 12, color: c.textMuted)),
            if (state.missingDue) ...[
              const SizedBox(height: 4),
              Text(
                'a repeating task needs a due date',
                style: TextStyle(fontSize: 12, color: c.tintRedText),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                icon(
                  Icons.calendar_today_outlined,
                  'Due date',
                  onDueDate,
                  set: due != null,
                ),
                if (canRepeat)
                  icon(
                    Icons.repeat,
                    'Repeat',
                    onRepeat,
                    set: state.repeat != null,
                  ),
                icon(Icons.flag_outlined, 'Priority', onPriority, set: true),
                if (isTeam) ...[
                  icon(
                    Icons.person_outline,
                    'Assignee',
                    state.members.isEmpty ? null : onAssignee,
                    set: assignee != null,
                  ),
                  icon(Icons.attach_file, 'Proof', onProof),
                ],
                const Spacer(),
                TextButton(
                  onPressed: state.canSubmit ? onDone : null,
                  child: Text(
                    'Done',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: state.canSubmit ? c.actionPrimary : c.textDisabled,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A rounded chip with an icon and a label. The new-project sheet's, until
/// phase 5 (B53) restyles it.
class SheetChip extends StatelessWidget {
  const SheetChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: c.surfaceRaised,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: iconColor ?? c.textMuted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: c.textDefault,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

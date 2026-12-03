import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_theme.dart';
import '../models.dart';
import '../task_rules.dart';
import '../../widgets/user_avatar.dart';
import 'task_badges.dart';

/// The task row (v2 frames `home ! default`; first drawn as hifi H1): the
/// assignee's avatar, then two lines. Line 1: the title and the due date
/// ("Overdue Oct 3" in red). Line 2: the task code and where the task lives
/// ("TECH-0141 · tech"), the priority badge, and the status badge on the right.
/// There is no checkbox: a task is moved on in Task Detail.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.now,
    required this.onTap,
    this.assignee,
    this.mine = false,
    this.tabName,
  });

  final Task task;
  final DateTime now;

  /// Opens Task Detail.
  final VoidCallback onTap;

  /// Whoever the task is assigned to, or the viewer for a personal task.
  /// Null when nobody.
  final User? assignee;

  /// [assignee] is the viewer: a solid blue avatar.
  final bool mine;

  /// Where the task lives: its division or project, after the code.
  final String? tabName;

  static Color priorityColor(
    Priority p, [
    AppPalette palette = AppPalette.light,
  ]) => switch (p) {
    Priority.urgent => V1Colors.destructive,
    Priority.high => palette.foreground,
    Priority.medium || Priority.low => palette.muted,
  };

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final done = task.status == TaskStatus.done;
    final overdue = isOverdue(task, now);
    final due = task.dueDate;
    final dateText = due == null
        ? ''
        : '${overdue ? 'Overdue ' : ''}${shortDate(due, now)}';
    // "TECH-0141 · tech": the code, then where the task lives (a division or a
    // project), with a space each side of the dot.
    final idText = [?task.code, ?tabName].join(' · ');
    final small = TextStyle(fontSize: 12, height: 15 / 12, color: c.textMuted);

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 10),
        child: Row(
          spacing: 12,
          children: [
            UserAvatar(assignee, mine: mine),
            Expanded(
              child: Column(
                spacing: 4,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, box) => Row(
                      spacing: 4,
                      children: [
                        Expanded(
                          child: Text(
                            task.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              height: 19 / 15,
                              color: done ? c.textMuted : c.textDefault,
                            ),
                          ),
                        ),
                        if (dateText.isNotEmpty)
                          // A long date gives way to the title past half the line.
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: box.maxWidth / 2,
                            ),
                            child: Text(
                              dateText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: overdue
                                  ? small.copyWith(color: c.tintRedText)
                                  : small,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    spacing: 8,
                    children: [
                      // One side takes what the status badge leaves, so the
                      // badge ends on the right edge, under the date. (A
                      // Flexible beside a Spacer would split the free space
                      // and leave half of it unused.)
                      Expanded(
                        child: Row(
                          spacing: 8,
                          children: [
                            if (idText.isNotEmpty)
                              Flexible(
                                child: Text(
                                  idText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: small,
                                ),
                              ),
                            PriorityBadge(task.priority),
                          ],
                        ),
                      ),
                      StatusBadge(task.status),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

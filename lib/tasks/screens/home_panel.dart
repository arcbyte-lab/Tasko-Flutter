import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/toast.dart';
import '../../notifications/notifications_screen.dart';
import '../home_cubit.dart';
import '../models.dart';
import '../tasks_api.dart';
import '../task_rules.dart';
import '../widgets/create_menu.dart';
import 'create_task_sheet.dart';
import 'home_view.dart';
import 'new_project_sheet.dart';
import 'task_detail_sheet.dart';

/// The create menu (B39), narrowed to what the viewer may do: New Project
/// and New Recurring Task for division leads only (0010, 0012, 0024).
/// Until phases 5 and 6, they open the current sheets.
List<CreateAction> createActions(BuildContext context, HomeState state) {
  final cubit = context.read<HomeCubit>();
  final api = context.read<TasksApi>();
  final places = [
    for (final t in state.tabs)
      if (t.kind != TabKind.myTasks && t.kind != TabKind.allTasks) t,
  ];
  final leads = state.tabs.where(canCreateProject).toList();
  final active = state.activeTab;
  return [
    if (leads.isNotEmpty)
      (
        icon: Icons.grid_view_outlined,
        label: 'New Project',
        onTap: () async {
          final tab = await showNewProjectSheet(
            context,
            api: api,
            divisions: leads,
            today: state.today,
          );
          if (tab != null) await cubit.addTab(tab);
        },
      ),
    (
      icon: Icons.add_box_outlined,
      label: 'New Task',
      onTap: () async {
        await showCreateTaskSheet(
          context,
          api: api,
          tab: active != null && places.contains(active)
              ? active
              : TaskTab.private,
          today: state.today,
          tabs: places,
        );
        await cubit.reload();
      },
    ),
    if (leads.where(canManageRepeats).isNotEmpty)
      (
        icon: Icons.repeat,
        label: 'New Recurring Task',
        // ponytail: phase 6 (B56) replaces this with the recurring sheet; until
        // then the create sheet's repeat chip makes one, in a lead division.
        onTap: () async {
          final divisions = leads.where(canManageRepeats).toList();
          await showCreateTaskSheet(
            context,
            api: api,
            tab: divisions.first,
            today: state.today,
            tabs: divisions,
          );
          await cubit.reload();
        },
      ),
  ];
}

/// Connects [HomeView] to [HomeCubit].
class HomePanel extends StatelessWidget {
  const HomePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HomeCubit>();
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) => HomeView(
        state: state,
        onSelectTab: cubit.selectTab,
        onDayTap: cubit.selectDay,
        onClearDay: cubit.clearDay,
        onMonthChange: cubit.changeMonth,
        onWeekChange: cubit.changeWeek,
        onToday: cubit.goToToday,
        onOpenMonth: cubit.openMonth,
        onFoldToWeek: cubit.foldToWeek,
        onToggleCompleted: cubit.toggleCompleted,
        onSearch: (q) => q.isEmpty ? cubit.stopSearch() : cubit.search(q),
        onRetry: cubit.load,
        // ponytail: B42 builds My Workbench.
        onOpenWorkbench: () => showToast(context, 'My Workbench comes next'),
        createActions: createActions(context, state),
        onNotifications: () async {
          await openNotifications(context);
          // Someone may have added the viewer to a project (decision 0010).
          await cubit.reloadTabs();
          await cubit.reload();
        },
        onOpen: (task) async {
          await showTaskDetailSheet(
            context,
            api: context.read<TasksApi>(),
            task: task,
            today: state.today,
          );
          await cubit.reload();
        },
      ),
    );
  }
}

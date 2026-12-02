import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/toast.dart';
import '../../notifications/notifications_screen.dart';
import '../home_cubit.dart';
import '../models.dart';
import '../tasks_api.dart';
import 'create_task_sheet.dart';
import 'home_view.dart';
import 'task_detail_sheet.dart';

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
        // ponytail: B42 builds My Workbench; B39 turns create into its menu.
        onOpenWorkbench: () => showToast(context, 'My Workbench comes next'),
        onCreate: () async {
          final api = context.read<TasksApi>();
          final places = [
            for (final t in state.tabs)
              if (t.kind != TabKind.myTasks && t.kind != TabKind.allTasks) t,
          ];
          final active = state.activeTab;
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

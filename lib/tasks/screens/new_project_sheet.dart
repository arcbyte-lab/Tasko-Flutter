import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/toast.dart';
import '../create_project_cubit.dart';

import '../../core/theme/app_theme.dart';
import '../models.dart';
import '../task_rules.dart';
import '../tasks_api.dart';
import '../widgets/pickers.dart';
import '../../widgets/chips.dart';

/// Opens the new-project sheet (arcbyte decision 0010) on
/// [CreateProjectCubit] (v2-B16), in the lead's division (one per user,
/// 0039). Resolves to the new project's tab, or null when dismissed. Until
/// v2-B19 draws `home ! create-project-sheet`, it keeps the v1 look.
Future<TaskTab?> showNewProjectSheet(
  BuildContext context, {
  required TasksApi api,
  required TaskTab division,
  required User me,
  required DateTime today,
}) => showModalBottomSheet<TaskTab>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: V1Colors.background,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
  ),
  builder: (sheet) => BlocProvider(
    create: (_) => CreateProjectCubit(
      api,
      divisionId: division.id,
      me: me,
      onCreated: (tab) => Navigator.pop(sheet, tab),
    ),
    child: V1Screen(NewProjectForm(today: today)),
  ),
);

/// Name, due date, and "done". A refused create toasts; the sheet stays open
/// to try again.
class NewProjectForm extends StatelessWidget {
  const NewProjectForm({super.key, required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CreateProjectCubit>();
    final s = context.watch<CreateProjectCubit>().state;
    return BlocListener<CreateProjectCubit, CreateProjectState>(
      listenWhen: (a, b) => !a.failed && b.failed,
      listener: (context, _) =>
          showToast(context, "Couldn't create the project"),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                autofocus: true,
                onChanged: cubit.nameChanged,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: V1Colors.foreground,
                ),
                decoration: const InputDecoration.collapsed(
                  hintText: 'new project',
                  hintStyle: TextStyle(color: V1Colors.placeholder),
                ),
              ),
              const SizedBox(height: 32),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SheetChip(
                    icon: Icons.calendar_today_outlined,
                    label: s.dueDate == null
                        ? 'due date'
                        : shortDate(s.dueDate!, today),
                    onTap: () async {
                      final v = await showPicker<DateTime>(
                        context,
                        DueDatePicker(initial: s.dueDate, today: today),
                      );
                      if (v != null) cubit.dueDateChanged(v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: s.canSave ? cubit.save : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: const Text('done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

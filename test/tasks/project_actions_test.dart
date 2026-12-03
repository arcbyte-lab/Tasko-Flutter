import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/fixture_tasks_api.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/http_tasks_api.dart' show ApiException;
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/project_cubits.dart';
import 'package:tasko/tasks/task_rules.dart';

import '../fixture.dart';

/// v2-B17: the project menu by role, Info, Edit, Duplicate and Cancel, on
/// the fixture's brand-refresh: Ana owner (tech admin), Citra PIC (tech
/// supervisor), Budi member, Dimas viewer.
void main() {
  final today = DateTime(2026, 10, 7);
  FixtureTasksApi api(String viewer) =>
      fixtureApi(today: today, viewer: viewer);
  Future<(List<TaskTab>, TaskTab)> brandFor(FixtureTasksApi a) async {
    final tabs = await a.myTabs();
    return (tabs, tabs.firstWhere((t) => t.name == 'brand-refresh'));
  }

  test(
    'the menu shows only what the viewer may do (owner, 2026-12-03)',
    () async {
      Future<List<String>> menu(String viewer) async {
        final (tabs, brand) = await brandFor(api(viewer));
        return [
          'Open info',
          'Open team',
          if (canDuplicateProject(brand, tabs)) 'Duplicate project',
          if (canEditProject(brand)) 'Edit project',
          if (canCancelProject(brand)) 'Cancel project',
        ];
      }

      expect(await menu('ana'), [
        'Open info',
        'Open team',
        'Duplicate project',
        'Edit project',
        'Cancel project',
      ]);
      expect(await menu('citra'), [
        'Open info',
        'Open team',
        'Duplicate project',
        'Edit project',
      ]);
      expect(await menu('budi'), ['Open info', 'Open team']);
      expect(await menu('dimas'), ['Open info', 'Open team']);
    },
  );

  test('Info: who runs it, and top-level live tasks by status', () async {
    final a = api('dimas');
    final (_, brand) = await brandFor(a);
    final info = await a.projectInfo(brand);
    expect(info.name, 'brand-refresh');
    expect(info.status, ProjectStatus.inProgress);
    expect(info.divisionName, 'tech');
    expect(info.owner?.name, 'Ana');
    expect(info.personInCharge?.name, 'Citra');
    expect(info.memberCount, 4);
    expect(info.counts, {
      TaskStatus.waiting: 3,
      TaskStatus.inProgress: 1,
      TaskStatus.review: 1,
      TaskStatus.done: 1,
    });
    expect((info.done, info.total), (1, 6));
    expect(info.dueDate, today.add(const Duration(days: 23)));
  });

  group('Edit', () {
    test('a PIC renames it; Home shows the new name on the chip', () async {
      final a = api('citra');
      final home = HomeCubit(a, now: () => today);
      await home.load();
      final (_, brand) = await brandFor(a);
      ProjectInfo? saved;
      final edit = EditProjectCubit(
        a,
        brand,
        await a.projectInfo(brand),
        onSaved: (i) => saved = i,
      );
      expect(edit.canSave, isFalse, reason: 'nothing changed');
      edit
        ..nameChanged('Brand 2027')
        ..dueDateChanged(DateTime(2026, 11, 2, 9, 30));
      expect(edit.state.dueDate, DateTime(2026, 11, 2));
      await edit.save();
      expect(saved?.name, 'Brand 2027');
      expect(saved?.dueDate, DateTime(2026, 11, 2));
      await home.reloadTabs();
      expect(home.state.tabs.map((t) => t.name), contains('Brand 2027'));
    });

    test('a blank name stays off; a refusal keeps the sheet', () async {
      final a = api('budi');
      final (_, brand) = await brandFor(a);
      final edit = EditProjectCubit(
        a,
        brand,
        await api('dimas').projectInfo((await brandFor(api('dimas'))).$2),
        onSaved: (_) => fail('a member may not edit'),
      )..nameChanged('  ');
      expect(edit.canSave, isFalse);
      edit.nameChanged('Mine now');
      await edit.save();
      expect(edit.state.failed, isTrue);
      expect(edit.state.name, 'Mine now');
    });
  });

  group('Duplicate', () {
    test('a lead copies it with its team; Home selects the copy', () async {
      final a = api('citra');
      final home = HomeCubit(a, now: () => today);
      await home.load();
      final (_, brand) = await brandFor(a);
      TaskTab? copy;
      final dup = DuplicateProjectCubit(a, brand, onCreated: (t) => copy = t);
      expect(dup.state.name, 'brand-refresh (copy)');
      dup.copyChanged(CopyMode.team);
      await dup.save();
      await home.addTab(copy!);
      expect(home.state.activeTab?.name, 'brand-refresh (copy)');
      expect(copy!.role, 'owner');
      final members = {
        for (final m in await a.membersOf(copy!)) m.user.name: m.role,
      };
      expect(members, {
        'Citra': 'owner',
        'Ana': 'member',
        'Budi': 'member',
        'Dimas': 'viewer',
      });
      final tasks = await a.tasksFor(copy!);
      expect(tasks, hasLength(6));
      expect(
        tasks.every((t) => t.status == TaskStatus.waiting && t.dueDate == null),
        isTrue,
      );
      expect(tasks.every((t) => t.assigneeId == null), isTrue);
    });

    test('with assignees, they stay; a non-lead is refused', () async {
      final a = api('citra');
      final (_, brand) = await brandFor(a);
      TaskTab? copy;
      await (DuplicateProjectCubit(
        a,
        brand,
        onCreated: (t) => copy = t,
      )..copyChanged(CopyMode.assignees)).save();
      final tasks = await a.tasksFor(copy!);
      expect(tasks.where((t) => t.assigneeId != null), isNotEmpty);

      final b = api('budi');
      final dup = DuplicateProjectCubit(
        b,
        (await brandFor(b)).$2,
        onCreated: (_) => fail('a member may not duplicate'),
      );
      await dup.save();
      expect(dup.state.failed, isTrue);
    });
  });

  group('Cancel', () {
    test('the owner cancels it; it leaves Home, which moves off it', () async {
      final a = api('ana');
      final home = HomeCubit(a, now: () => today);
      await home.load();
      final brand = home.state.tabs.firstWhere(
        (t) => t.name == 'brand-refresh',
      );
      await home.selectTab(brand);
      await home.cancelProject(brand);
      expect(
        home.state.tabs.map((t) => t.name),
        isNot(contains('brand-refresh')),
      );
      expect(home.state.activeTab, isNot(brand));
    });

    test('a PIC may not cancel it', () async {
      final a = api('citra');
      final home = HomeCubit(a, now: () => today);
      await home.load();
      final brand = home.state.tabs.firstWhere(
        (t) => t.name == 'brand-refresh',
      );
      await expectLater(
        home.cancelProject(brand),
        throwsA(isA<ApiException>()),
      );
      expect(home.state.tabs, contains(brand));
    });
  });
}

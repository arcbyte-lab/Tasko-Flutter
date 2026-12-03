import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/tasks/create_project_cubit.dart';
import 'package:tasko/tasks/fixture_tasks_api.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/models.dart';
import 'package:tasko/tasks/task_rules.dart';

import '../fixture.dart';

/// v2-B16: creating a project (0010), members and their roles, one owner
/// (0023), on the fixture as Ana, tech's admin.
void main() {
  final today = DateTime(2026, 10, 7);
  late FixtureTasksApi api;
  late User ana;
  late CreateProjectCubit cubit;
  TaskTab? created;

  Future<User> user(String slug) async => (await api.searchUsers(slug)).first;

  setUp(() async {
    created = null;
    api = fixtureApi(today: today, viewer: 'ana');
    ana = await api.me();
    cubit = CreateProjectCubit(
      api,
      divisionId: (await api.myTabs()).firstWhere(canCreateProject).id,
      me: ana,
      onCreated: (t) => created = t,
    );
  });

  test('Done is off until the name has more than spaces', () {
    expect(cubit.state.canSave, isFalse);
    cubit.nameChanged('   ');
    expect(cubit.state.canSave, isFalse);
    cubit.nameChanged('Launch');
    expect(cubit.state.canSave, isTrue);
  });

  test(
    'members start as Member; the creator and repeats are skipped',
    () async {
      final budi = await user('budi');
      cubit
        ..addMember(budi)
        ..addMember(budi)
        ..addMember(ana)
        ..addMember(await user('gita'));
      expect(cubit.state.members.map((m) => (m.user.name, m.role)), [
        ('Budi', 'member'),
        ('Gita', 'member'),
      ]);
    },
  );

  test('roles change, but never to Owner; members can be removed', () async {
    final budi = await user('budi');
    cubit
      ..addMember(budi)
      ..setRole(budi.id, 'person-in-charge');
    expect(cubit.state.members.single.role, 'person-in-charge');
    cubit.setRole(budi.id, 'owner');
    expect(cubit.state.members.single.role, 'person-in-charge');
    cubit.removeMember(budi.id);
    expect(cubit.state.members, isEmpty);
  });

  test('a due date keeps only its day', () {
    cubit.dueDateChanged(DateTime(2026, 11, 2, 9, 30));
    expect(cubit.state.dueDate, DateTime(2026, 11, 2));
    cubit.dueDateChanged(null);
    expect(cubit.state.dueDate, isNull);
  });

  test('Done creates it in one call, with the members; Ana owns it', () async {
    final budi = await user('budi');
    final gita = await user('gita');
    cubit
      ..nameChanged('  Launch ')
      ..descriptionChanged('  The 2027 launch. ')
      ..addMember(budi)
      ..addMember(gita)
      ..setRole(budi.id, 'person-in-charge');
    await cubit.save();
    expect(created?.name, 'Launch');
    expect(created?.role, 'owner');
    expect(cubit.state.failed, isFalse);
    expect((await api.myTabs()).map((t) => t.name), contains('Launch'));
    final members = await api.membersOf(created!);
    expect(members.map((m) => (m.user.name, m.role)), [
      ('Ana', 'owner'),
      ('Budi', 'person-in-charge'),
      ('Gita', 'member'),
    ]);
  });

  test(
    'a refusal keeps the sheet: failed, not saving, nothing created',
    () async {
      final mira = fixtureApi(today: today);
      final c = CreateProjectCubit(
        mira,
        divisionId: 1,
        me: await mira.me(),
        onCreated: (t) => created = t,
      )..nameChanged('Launch');
      await c.save();
      expect(c.state.failed, isTrue);
      expect(c.state.saving, isFalse);
      expect(c.state.name, 'Launch');
      expect(created, isNull);
      c.nameChanged('Launch 2');
      expect(c.state.failed, isFalse, reason: 'cleared on the next edit');
    },
  );

  test('Home adds the new project and selects its chip', () async {
    final home = HomeCubit(api, now: () => today);
    await home.load();
    cubit.nameChanged('Launch');
    await cubit.save();
    await home.addTab(created!);
    expect(home.state.activeTab?.name, 'Launch');
    expect(home.state.tabs.map((t) => t.name), contains('Launch'));
  });

  test('only a division lead sees New Project (0010)', () async {
    expect((await api.myTabs()).where(canCreateProject), isNotEmpty);
    final mira = fixtureApi(today: today);
    expect((await mira.myTabs()).where(canCreateProject), isEmpty);
  });
}

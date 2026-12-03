import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/account/profile_cubit.dart';
import 'package:tasko/tasks/fixture_tasks_api.dart';
import 'package:tasko/tasks/http_tasks_api.dart' show ApiException;
import 'package:tasko/tasks/models.dart';

import '../fixture.dart';

/// A server that refuses with [status].
class _Refusing extends FixtureTasksApi {
  _Refusing(this.status)
    : super.fromJson(fixtureJson(), today: DateTime(2026, 10, 7));

  final int status;

  @override
  Future<User> updateMe({String? name, String? email}) async =>
      throw ApiException(status, 'no');
}

/// v2-B12: saving the profile (0031); an email change signs out (0039).
void main() {
  late FixtureTasksApi api;
  late ProfileCubit cubit;
  User? saved;
  String? signedOutWith;

  ProfileCubit cubitOn(FixtureTasksApi a, User me) => ProfileCubit(
    a,
    me,
    onSaved: (u) => saved = u,
    onEmailChanged: (e) => signedOutWith = e,
  );

  setUp(() async {
    saved = null;
    signedOutWith = null;
    api = fixtureApi(today: DateTime(2026, 10, 7));
    cubit = cubitOn(api, await api.me());
  });

  test('loads the name and email; Save is off until something changes', () {
    expect(cubit.state.name, 'Mira');
    expect(cubit.state.email, 'mira@arcbyte.dev');
    expect(cubit.state.canSave, isFalse);
    cubit.nameChanged('Mira ');
    expect(cubit.state.canSave, isFalse, reason: 'trimmed, it is the same');
    cubit.nameChanged('Mira L');
    expect(cubit.state.canSave, isTrue);
  });

  test('Save is off for an empty name or a bad email', () {
    cubit.nameChanged('   ');
    expect(cubit.state.canSave, isFalse);
    cubit.nameChanged('Mira L');
    cubit.emailChanged('not-an-email');
    expect(cubit.state.canSave, isFalse);
  });

  test('a new name is saved, and handed on; no sign-out', () async {
    cubit.nameChanged('  Mira Lestari ');
    await cubit.save();
    expect(saved?.name, 'Mira Lestari');
    expect(signedOutWith, isNull);
    expect((await api.me()).name, 'Mira Lestari');
    expect(cubit.state.canSave, isFalse, reason: 'saved is the new loaded');
  });

  test('a new email signs out, with the email to fill in', () async {
    cubit.emailChanged('mira.l@arcbyte.dev');
    await cubit.save();
    expect(signedOutWith, 'mira.l@arcbyte.dev');
    expect(saved, isNull);
  });

  test('the same email in another case is saved without a sign-out', () async {
    cubit.emailChanged('Mira@Arcbyte.dev');
    await cubit.save();
    expect(signedOutWith, isNull);
    expect(saved?.email, 'Mira@Arcbyte.dev');
  });

  test('a taken email shows under the field, until it is edited', () async {
    cubit.emailChanged('ANA@arcbyte.dev');
    await cubit.save();
    expect(cubit.state.emailTaken, isTrue);
    expect(cubit.state.failed, isFalse);
    expect(cubit.state.saving, isFalse);
    expect(signedOutWith, isNull);
    cubit.emailChanged('ana2@arcbyte.dev');
    expect(cubit.state.emailTaken, isFalse);
  });

  test('another failure keeps the form, for the page to toast', () async {
    final c = cubitOn(_Refusing(500), await api.me())..nameChanged('Mira L');
    await c.save();
    expect(c.state.failed, isTrue);
    expect(c.state.name, 'Mira L');
    expect(saved, isNull);
  });

  test('Cancel drops the changes', () {
    cubit
      ..nameChanged('Someone')
      ..emailChanged('x@y.z')
      ..cancel();
    expect(cubit.state.name, 'Mira');
    expect(cubit.state.email, 'mira@arcbyte.dev');
  });
}

import 'package:flutter_bloc/flutter_bloc.dart';

import '../tasks/http_tasks_api.dart' show ApiException;
import '../tasks/models.dart';
import '../tasks/tasks_api.dart';

/// Loose on purpose, as the server's: an @ with something either side and a
/// dot after it.
bool isValidEmail(String s) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s);

class ProfileState {
  const ProfileState({
    required this.user,
    required this.name,
    required this.email,
    this.saving = false,
    this.emailTaken = false,
    this.failed = false,
  });

  /// As loaded: what Cancel goes back to.
  final User user;
  final String name;
  final String email;
  final bool saving;

  /// The server's 409: shown under the email field.
  final bool emailTaken;

  /// Any other failure; the page toasts and keeps the form.
  final bool failed;

  bool get nameValid => name.trim().isNotEmpty;
  bool get emailValid => isValidEmail(email.trim());
  bool get changed =>
      name.trim() != user.name || email.trim() != (user.email ?? '');
  bool get canSave => changed && nameValid && emailValid && !saving;

  ProfileState copyWith({
    String? name,
    String? email,
    bool? saving,
    bool? emailTaken,
    bool? failed,
  }) => ProfileState(
    user: user,
    name: name ?? this.name,
    email: email ?? this.email,
    saving: saving ?? this.saving,
    emailTaken: emailTaken ?? this.emailTaken,
    failed: failed ?? this.failed,
  );
}

/// Edit profile's form (v2-B12, 0031): the name and email as typed. Saving
/// with a new email signs out, since the server ended every login (0039):
/// [onEmailChanged] gets the new email. Otherwise [onSaved] gets the new user.
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit(
    this._api,
    User user, {
    required this.onSaved,
    required this.onEmailChanged,
  }) : super(
         ProfileState(user: user, name: user.name, email: user.email ?? ''),
       );

  final TasksApi _api;
  final void Function(User user) onSaved;
  final void Function(String email) onEmailChanged;

  void nameChanged(String name) =>
      emit(state.copyWith(name: name, failed: false));

  void emailChanged(String email) =>
      emit(state.copyWith(email: email, emailTaken: false, failed: false));

  /// Drops the changes.
  void cancel() => emit(
    ProfileState(
      user: state.user,
      name: state.user.name,
      email: state.user.email ?? '',
    ),
  );

  Future<void> save() async {
    if (!state.canSave) return;
    final s = state;
    final name = s.name.trim();
    final email = s.email.trim();
    emit(s.copyWith(saving: true, failed: false, emailTaken: false));
    try {
      final user = await _api.updateMe(
        name: name == s.user.name ? null : name,
        email: email == s.user.email ? null : email,
      );
      // The same address in another case isn't a change on the server either.
      if (email.toLowerCase() != (s.user.email ?? '').toLowerCase()) {
        return onEmailChanged(email);
      }
      emit(ProfileState(user: user, name: user.name, email: user.email ?? ''));
      onSaved(user);
    } on ApiException catch (e) {
      emit(
        state.copyWith(
          saving: false,
          emailTaken: e.status == 409,
          failed: e.status != 409,
        ),
      );
    } catch (_) {
      emit(state.copyWith(saving: false, failed: true));
    }
  }
}

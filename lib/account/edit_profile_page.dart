import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart' show fontFamily;
import '../core/toast.dart';
import '../widgets/back_pill.dart';
import '../widgets/labeled_field.dart';
import '../widgets/user_avatar.dart';
import 'profile_cubit.dart';

/// Edit profile (v2-B15), frame `account ! edit-profile-page`, on
/// [ProfileCubit] (v2-B12): the photo row, FULL NAME, EMAIL, and ROLE AND
/// DIVISION read-only ("Set by your admin", 0039). Cancel and the back pill
/// drop the changes. Change photo picks one from the phone and uploads it
/// at once (v2-B13).
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.role,
    required this.onBack,
    this.pickPhoto = pickPhotoFromPhone,
  });

  /// "Member @tech", or null outside any division.
  final String? role;
  final VoidCallback onBack;

  /// The picked photo, or null when the user backs out. Tests stand in for
  /// the phone's picker here.
  final Future<PickedPhoto?> Function() pickPhoto;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

/// The phone's photo picker. The bytes are read only if the size passes.
Future<PickedPhoto?> pickPhotoFromPhone() async {
  final f = await FilePicker.pickFile(type: FileType.image);
  if (f == null) return null;
  return (size: await f.length() ?? 0, read: f.readAsBytes);
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final ProfileState _start = context.read<ProfileCubit>().state;
  late final _name = TextEditingController(text: _start.name);
  late final _email = TextEditingController(text: _start.email);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  void _cancel() {
    context.read<ProfileCubit>().cancel();
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cubit = context.read<ProfileCubit>();
    final s = context.watch<ProfileCubit>().state;
    final label = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.18,
      color: c.textMuted,
    );
    ButtonStyle button(Color bg, Color fg) => FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(44),
      shape: const StadiumBorder(),
      backgroundColor: bg,
      foregroundColor: fg,
      disabledBackgroundColor: c.actionPrimaryDisabled,
      disabledForegroundColor: c.textOnColor,
      textStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
    );
    return MultiBlocListener(
      listeners: [
        BlocListener<ProfileCubit, ProfileState>(
          listenWhen: (a, b) => !a.failed && b.failed,
          listener: (context, _) =>
              showToast(context, "Couldn't save your profile"),
        ),
        BlocListener<ProfileCubit, ProfileState>(
          listenWhen: (a, b) =>
              b.photoError != null && a.photoError != b.photoError,
          listener: (context, s) => showToast(context, s.photoError!),
        ),
      ],
      child: Scaffold(
        backgroundColor: c.surfaceBase,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  // Frame: the back pill 13 into the actions strip, the
                  // title at 78, the body at 160.
                  padding: const EdgeInsets.fromLTRB(15, 13, 15, 24),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: BackPill(_cancel, label: 'MY ACCOUNT'),
                    ),
                    const SizedBox(height: 37),
                    Text(
                      'Edit profile',
                      style: TextStyle(
                        fontSize: 28,
                        height: 36 / 28,
                        letterSpacing: -1,
                        fontWeight: FontWeight.w500,
                        color: c.textStrong,
                      ),
                    ),
                    const SizedBox(height: 46),
                    Row(
                      children: [
                        UserAvatar(s.user, mine: true, size: 64),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: s.photoUploading
                                    ? null
                                    : () async {
                                        final photo = await widget.pickPhoto();
                                        if (photo != null) {
                                          await cubit.changePhoto(photo);
                                        }
                                      },
                                child: Text(
                                  s.photoUploading
                                      ? 'Uploading…'
                                      : 'Change photo',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: c.tintBlueText,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'JPG or PNG, up to 5 MB',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textSubtle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    LabeledField(
                      label: 'FULL NAME',
                      fieldKey: const Key('profile-name'),
                      controller: _name,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.next,
                      onChanged: cubit.nameChanged,
                    ),
                    const SizedBox(height: 20),
                    LabeledField(
                      label: 'EMAIL',
                      fieldKey: const Key('profile-email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.done,
                      onChanged: cubit.emailChanged,
                      onSubmitted: (_) => cubit.save(),
                      error: s.emailTaken
                          ? 'That email is already in use'
                          : null,
                    ),
                    const SizedBox(height: 20),
                    Text('ROLE AND DIVISION', style: label),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.borderDefault),
                      ),
                      child: Text(
                        widget.role ?? 'No division',
                        style: TextStyle(fontSize: 15, color: c.textMuted),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Set by your admin.',
                      style: TextStyle(fontSize: 12, color: c.textSubtle),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 8, 15, 12),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _cancel,
                        style: button(c.surfaceRaised, c.textStrong),
                        child: const Text('Cancel'),
                      ),
                    ),
                    Expanded(
                      child: FilledButton(
                        onPressed: s.canSave ? cubit.save : null,
                        style: button(c.actionPrimary, c.textOnColor),
                        child: Text(s.saving ? 'Saving…' : 'Save changes'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The appearance choice: System, Dark or Light, as a [ThemeMode]. Dark
/// until a choice is made (B30). The choice stays on the device, not on the
/// server (B31).
class AppearanceCubit extends Cubit<ThemeMode> {
  AppearanceCubit({this.storage = const FlutterSecureStorage()})
    : super(ThemeMode.dark);

  final FlutterSecureStorage storage;
  static const _key = 'appearance';

  /// Reads the stored choice. If there is none, or it can't be read, the
  /// theme stays Dark.
  Future<void> load() async {
    try {
      final stored = ThemeMode.values
          .asNameMap()[await storage.read(key: _key)];
      if (stored != null) emit(stored);
    } catch (_) {}
  }

  /// Saves first, then applies. If the save fails, the theme stays as it
  /// was and the error reaches the app's toast.
  Future<void> choose(ThemeMode mode) async {
    await storage.write(key: _key, value: mode.name);
    emit(mode);
  }
}

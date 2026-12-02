import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/appearance_cubit.dart';

/// Storage whose writes fail, as a full or locked keystore would.
class _FailingStorage extends FlutterSecureStorage {
  const _FailingStorage();

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw PlatformException(code: 'write-failed');
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  for (final mode in ThemeMode.values) {
    test('${mode.name} applies right away and survives a restart', () async {
      final cubit = AppearanceCubit();
      await cubit.choose(mode);
      expect(cubit.state, mode);

      final restarted = AppearanceCubit();
      await restarted.load();
      expect(restarted.state, mode);
    });
  }

  test('nothing stored: Dark', () async {
    final cubit = AppearanceCubit();
    await cubit.load();
    expect(cubit.state, ThemeMode.dark);
  });

  test('a failed save keeps the theme and reports the error', () async {
    final cubit = AppearanceCubit(storage: const _FailingStorage());
    await expectLater(
      cubit.choose(ThemeMode.light),
      throwsA(isA<PlatformException>()),
    );
    expect(cubit.state, ThemeMode.dark);
  });
}

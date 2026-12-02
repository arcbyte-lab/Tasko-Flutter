import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_colors.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/core/theme/appearance_cubit.dart';

void main() {
  test('dark is the choice before any is made', () {
    expect(AppearanceCubit().state, ThemeMode.dark);
  });

  test('tokens match the FigCraft colour guide', () {
    expect(AppColors.dark.surfaceBase, const Color(0xFF131313));
    expect(AppColors.light.surfaceBase, const Color(0xFFFAFAFA));
    expect(AppColors.dark.brand, const Color(0xFFFE5900));
    expect(darkTheme.brightness, Brightness.dark);
    expect(lightTheme.brightness, Brightness.light);
  });

  Future<Color Function()> pumpApp(WidgetTester tester, ThemeMode mode) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: mode,
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpAndSettle(); // the theme animates between modes
    return () => AppColors.of(ctx).surfaceBase;
  }

  testWidgets('System follows the phone and switches live', (tester) async {
    final phone = tester.platformDispatcher;
    addTearDown(phone.clearPlatformBrightnessTestValue);

    phone.platformBrightnessTestValue = Brightness.light;
    final colors = await pumpApp(tester, ThemeMode.system);
    expect(colors(), AppColors.light.surfaceBase);

    phone.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(colors(), AppColors.dark.surfaceBase);
  });

  testWidgets('a chosen Dark or Light ignores the phone', (tester) async {
    final phone = tester.platformDispatcher;
    addTearDown(phone.clearPlatformBrightnessTestValue);
    phone.platformBrightnessTestValue = Brightness.light;

    expect(
      (await pumpApp(tester, ThemeMode.dark))(),
      AppColors.dark.surfaceBase,
    );
    expect(
      (await pumpApp(tester, ThemeMode.light))(),
      AppColors.light.surfaceBase,
    );
  });
}

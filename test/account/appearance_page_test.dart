import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/account/account_tab.dart';
import 'package:tasko/account/appearance_page.dart';
import 'package:tasko/core/theme/app_colors.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/core/theme/appearance_cubit.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  /// The account tab in an app whose theme follows the cubit, as main.dart.
  Future<AppearanceCubit> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(426 * 3, 930 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final cubit = AppearanceCubit();
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: BlocBuilder<AppearanceCubit, ThemeMode>(
          builder: (context, mode) => MaterialApp(
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: mode,
            home: Scaffold(body: AccountTab(onLogOut: () {})),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    return cubit;
  }

  /// The option row whose check shows.
  String checked(WidgetTester tester) {
    final row = find.ancestor(
      of: find.byIcon(Icons.check),
      matching: find.byType(Row),
    );
    return ['System', 'Dark', 'Light'].firstWhere(
      (o) => find
          .descendant(of: row.first, matching: find.text(o))
          .evaluate()
          .isNotEmpty,
    );
  }

  Color background(WidgetTester tester) =>
      AppColors.of(tester.element(find.byType(AppearancePage))).surfaceBase;

  testWidgets('Dark is checked before any choice', (tester) async {
    await pump(tester);
    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('Changes apply right away.'), findsOneWidget);
    expect(checked(tester), 'Dark');
    expect(background(tester), AppColors.dark.surfaceBase);
  });

  testWidgets('a tap moves the check and the theme changes at once', (
    tester,
  ) async {
    final cubit = await pump(tester);
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(cubit.state, ThemeMode.light);
    expect(checked(tester), 'Light');
    expect(background(tester), AppColors.light.surfaceBase);
  });

  testWidgets('the back pill returns to the account tab', (tester) async {
    await pump(tester);
    await tester.tap(find.text('MY ACCOUNT'));
    await tester.pumpAndSettle();
    expect(find.byType(AppearancePage), findsNothing);
    expect(find.text('Appearance'), findsOneWidget);
  });
}

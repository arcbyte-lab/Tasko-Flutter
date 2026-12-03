import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/account/account_tab.dart';
import 'package:tasko/account/appearance_page.dart';
import 'package:tasko/core/theme/app_colors.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/core/theme/appearance_cubit.dart';

import '../fixture.dart';

/// v2-B14: My Account (`account ! main`) and Appearance
/// (`account ! appearence-setting-page`) against their frames, on the
/// fixture, in dark and light.
void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  for (final (mode, theme, colors) in [
    ('dark', darkTheme, AppColors.dark),
    ('light', lightTheme, AppColors.light),
  ]) {
    group(mode, () {
      var loggedOut = 0;

      Future<void> pump(WidgetTester tester, {String viewer = 'mira'}) async {
        tester.view.physicalSize = const Size(426 * 3, 930 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final api = fixtureApi(today: DateTime(2026, 10, 7), viewer: viewer);
        final user = await api.me();
        final tabs = await api.myTabs();
        loggedOut = 0;
        await tester.pumpWidget(
          BlocProvider(
            create: (_) => AppearanceCubit(),
            child: MaterialApp(
              theme: theme,
              home: Scaffold(
                body: AccountTab(
                  onLogOut: () => loggedOut++,
                  user: user,
                  tabs: tabs,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Color textColor(WidgetTester tester, String text) =>
          tester.widget<Text>(find.text(text)).style!.color!;

      testWidgets('account ! main: title, name and role, the three cards', (
        tester,
      ) async {
        await pump(tester);
        expect(find.text('My Account'), findsOneWidget);
        expect(find.text('Mira'), findsOneWidget);
        expect(find.text('Member @tech'), findsOneWidget);
        expect(find.text('PROFILE'), findsOneWidget);
        expect(find.text('Edit profile'), findsOneWidget);
        expect(find.text('Change password'), findsOneWidget);
        expect(find.text('PREFERENCES'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('Dark'), findsOneWidget, reason: 'the choice');
        expect(textColor(tester, 'Log out'), colors.actionDanger);
        expect(textColor(tester, 'PROFILE'), colors.textMuted);
        expect(find.byIcon(Icons.chevron_right), findsNWidgets(3));

        await tester.tap(find.text('Log out'));
        expect(loggedOut, 1);
      });

      testWidgets('a long name ends in an ellipsis, the pill still shows', (
        tester,
      ) async {
        await pump(tester, viewer: 'rangga');
        final name = tester.widget<Text>(
          find.text('Rangga Aditya Pratama Wijayakusuma'),
        );
        expect(name.overflow, TextOverflow.ellipsis);
        expect(tester.takeException(), isNull, reason: 'no overflow');
        expect(find.textContaining('@'), findsOneWidget);
      });

      testWidgets('Appearance: three choices, the note, back to My Account', (
        tester,
      ) async {
        await pump(tester);
        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();
        expect(find.byType(AppearancePage), findsOneWidget);
        for (final t in [
          'THEME',
          'System',
          "Follows your phone's setting",
          'Dark',
          'Light text on a dark background',
          'Light',
          'Dark text on a light background',
          'Changes apply right away.',
        ]) {
          expect(find.text(t), findsOneWidget, reason: t);
        }
        expect(
          textColor(tester, 'Changes apply right away.'),
          colors.textSubtle,
        );

        await tester.tap(find.text('System'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('MY ACCOUNT'));
        await tester.pumpAndSettle();
        expect(find.text('System'), findsOneWidget, reason: 'the new choice');
      });
    });
  }
}

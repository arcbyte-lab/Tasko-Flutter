import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:tasko/auth/login_screen.dart';
import 'package:tasko/core/theme/app_colors.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/http_tasks_api.dart';
import 'package:tasko/tasks/models.dart';

void main() {
  String? token;

  Future<void> pump(
    WidgetTester tester,
    Future<(String, User)> Function(String, String) logIn, {
    ThemeData? theme,
  }) async {
    token = null;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? darkTheme,
        home: LoginScreen(onLogin: (t, _) => token = t, logIn: logIn),
      ),
    );
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).first, ' mira@arcbyte.dev ');
    await tester.enterText(find.byType(TextField).last, 'secret');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
  }

  testWidgets('after an email change, the email is filled in (0039)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: LoginScreen(onLogin: (_, _) {}, email: 'mira.l@arcbyte.dev'),
      ),
    );
    expect(find.text('mira.l@arcbyte.dev'), findsOneWidget);
  });

  testWidgets('the server accepts: the token goes on', (tester) async {
    String? sentEmail;
    await pump(tester, (email, password) async {
      sentEmail = email;
      return ('tok', const User(id: 1, name: 'Mira'));
    });
    await submit(tester);
    expect(sentEmail, 'mira@arcbyte.dev');
    expect(token, 'tok');
  });

  testWidgets('the server refuses: its message shows', (tester) async {
    await pump(
      tester,
      (_, _) async =>
          throw const ApiException(401, 'Invalid email or password'),
    );
    await submit(tester);
    expect(find.text('Invalid email or password'), findsOneWidget);
    expect(token, isNull);
  });

  testWidgets('no server: "Can\'t reach the server"', (tester) async {
    await pump(tester, (_, _) async => throw ClientException('offline'));
    await submit(tester);
    expect(find.text("Can't reach the server"), findsOneWidget);
  });

  for (final (name, theme, colors) in [
    ('dark', darkTheme, AppColors.dark),
    ('light', lightTheme, AppColors.light),
  ]) {
    testWidgets('$name: drawn from the $name tokens', (tester) async {
      await pump(
        tester,
        (_, _) async => throw UnimplementedError(),
        theme: theme,
      );
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, colors.surfaceBase);
      expect(
        tester.widget<Text>(find.text('Tasko')).style?.color,
        colors.textStrong,
      );
    });
  }
}

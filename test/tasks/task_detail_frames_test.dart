import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/screens/task_detail_page.dart';

import '../fixture.dart';

/// v2-B25: the detail on the fixture's F5 cases, in dark and light: the
/// reviewer chip, the task's own discussion, and a link standing in for an
/// Image proof.
void main() {
  final today = DateTime(2026, 10, 7, 10);

  Future<void> open(
    WidgetTester tester,
    ThemeData theme,
    String viewer,
    String slug,
  ) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = fixtureApi(today: today, viewer: viewer);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openTaskDetail(
              context,
              api: api,
              task: api.taskOf(slug),
              today: today,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  for (final (mode, theme) in [('dark', darkTheme), ('light', lightTheme)]) {
    group(mode, () {
      testWidgets('the reviewer chip names the project task’s reviewers', (
        tester,
      ) async {
        await open(tester, theme, 'budi', 'web-resubmitted');
        expect(find.text('Reviews: Ana, Mira'), findsOneWidget);
      });

      testWidgets('the task’s discussion: its thread, then a new comment', (
        tester,
      ) async {
        await open(tester, theme, 'budi', 'web-resubmitted');
        await tester.tap(find.byTooltip('Discussion'));
        await tester.pumpAndSettle();
        expect(find.text('DISCUSSION · 3'), findsOneWidget);
        expect(find.text('Added them under Breaking changes.'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Write a comment…'),
          'Sent the new link',
        );
        await tester.tap(find.byTooltip('Send'));
        await tester.pumpAndSettle();
        expect(find.text('DISCUSSION · 4'), findsOneWidget);
        expect(find.text('Sent the new link'), findsOneWidget);
      });

      testWidgets('an Image task asks for a link to the image', (tester) async {
        await open(tester, theme, 'budi', 'web-needs-proof');
        await tester.tap(find.text('Submit proof'));
        await tester.pumpAndSettle();
        expect(find.textContaining('link to the image'), findsWidgets);
      });

      testWidgets('a parent with its sub-tasks, "1 of 4"', (tester) async {
        await open(tester, theme, 'budi', 'web-parent');
        expect(find.text('1 of 4'), findsOneWidget);
        expect(find.text('Wire the save button'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}

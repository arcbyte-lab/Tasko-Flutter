import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/home_cubit.dart';
import 'package:tasko/tasks/screens/home_panel.dart';
import 'package:tasko/tasks/screens/home_view.dart';
import 'package:tasko/tasks/tasks_api.dart';

void main() {
  final now = DateTime(2026, 10, 7, 10);

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = FakeTasksApi(today: now);
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: RepositoryProvider<TasksApi>.value(
          value: api,
          child: BlocProvider(
            create: (_) => HomeCubit(api, now: () => now)..load(),
            child: const HomePanel(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(TabChips),
        matching: find.text('tasko-web'),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('search narrows the list and hides headers; clearing ends it', (
    tester,
  ) async {
    await pump(tester);
    final field = find.descendant(
      of: find.byType(SearchPill),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'DEPLOY');
    await tester.pumpAndSettle();

    expect(find.text('Deploy staging'), findsOneWidget);
    expect(find.text('Fix login redirect'), findsNothing);
    expect(find.text('TOMORROW'), findsNothing);

    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(find.text('Fix login redirect'), findsOneWidget);
  });
}

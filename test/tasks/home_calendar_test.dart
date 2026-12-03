import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tasko/core/theme/app_theme.dart';
import 'package:tasko/tasks/widgets/home_calendar.dart';

void main() {
  testWidgets('a folded week is named by its Thursday: Nov 30 is December', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: HomeCalendar(
            month: DateTime(2026, 11),
            week: DateTime(2026, 11, 30),
            today: DateTime(2026, 12, 3),
            taskDays: const {},
            selectedDay: null,
            showsWeek: true,
            onDayTap: (_) {},
            onMonthChange: (_) {},
            onWeekChange: (_) {},
            onToday: () {},
          ),
        ),
      ),
    );
    expect(find.textContaining('December'), findsOneWidget);
    expect(find.textContaining('November'), findsNothing);
  });
}

import 'models.dart';
import 'task_rules.dart';

// Recurring tasks' dates and words (arcbyte decision 0024), as Tasko-API's
// src/repeat.ts and src/recurring.ts work them out. Times are the team's
// wall clock; the fixture's local clock stands in for it.

/// The step after [due] by [r]: N days, the next listed weekday (or N weeks
/// on from this Monday), or N months or years with month ends clamped.
DateTime nextDue(DateTime due, Repeat r) {
  DateTime at(int y, int m, int d) => DateTime(y, m, d, due.hour, due.minute);
  switch (r.unit) {
    case RepeatUnit.day:
      return at(due.year, due.month, due.day + r.every);
    case RepeatUnit.week when r.weekdays.isNotEmpty:
      final later = r.weekdays.where((w) => w > due.weekday).firstOrNull;
      return later != null
          ? at(due.year, due.month, due.day + later - due.weekday)
          : at(
              due.year,
              due.month,
              due.day +
                  7 * r.every -
                  (due.weekday - 1) +
                  (r.weekdays.first - 1),
            );
    case RepeatUnit.week:
      return at(due.year, due.month, due.day + 7 * r.every);
    case RepeatUnit.month || RepeatUnit.year:
      final months = r.unit == RepeatUnit.month ? r.every : 12 * r.every;
      final first = DateTime(due.year, due.month + months);
      final last = DateTime(first.year, first.month + 1, 0).day;
      return at(first.year, first.month, due.day.clamp(1, last));
  }
}

DateTime _atTime(DateTime day, String time) {
  final [h, m] = time.split(':').map(int.parse).toList();
  return DateTime(day.year, day.month, day.day, h, m);
}

/// The first slot of [r] at [time] on or after [from].
DateTime firstSlot(Repeat r, String time, DateTime from) {
  var slot = _atTime(from, time);
  if (r.unit == RepeatUnit.week && r.weekdays.isNotEmpty) {
    while (!r.weekdays.contains(slot.weekday)) {
      slot = DateTime(
        slot.year,
        slot.month,
        slot.day + 1,
        slot.hour,
        slot.minute,
      );
    }
  }
  while (slot.isBefore(from)) {
    slot = nextDue(slot, r);
  }
  return slot;
}

/// The slot after [after] at [time] now, skipping steps before [now]: no
/// catch-up. Steps from [after], so every N weeks keeps its weeks.
DateTime nextSlot(Repeat r, String time, DateTime after, DateTime now) {
  DateTime step(DateTime s) => _atTime(nextDue(s, r), time);
  var slot = step(after);
  while (slot.isBefore(now)) {
    slot = step(slot);
  }
  return slot;
}

/// [slot] falls past the end: after N tasks, or after the end day.
bool pastEnd(Repeat r, DateTime slot, int runCount) =>
    (r.count != null && runCount >= r.count!) ||
    (r.until != null &&
        DateTime(slot.year, slot.month, slot.day).isAfter(r.until!));

/// "Thu, Oct 8", or with the year outside [now]'s.
String dayLabel(DateTime d, DateTime now) =>
    '${weekdayShort[d.weekday - 1]}, ${shortDate(d, now)}';

/// "Every weekday", "Every day", "Every 2 weeks on Fri", "Every week on Mon
/// and Thu", "Every 3 months".
String everyLabel(Repeat r) {
  if (r.unit == RepeatUnit.week &&
      r.every == 1 &&
      r.weekdays.length == 5 &&
      r.weekdays.every((d) => d <= 5)) {
    return 'Every weekday';
  }
  final unit = r.every == 1 ? r.unit.name : '${r.every} ${r.unit.name}s';
  final days = [for (final d in r.weekdays) weekdayShort[d - 1]];
  final on = r.unit != RepeatUnit.week || days.isEmpty
      ? ''
      : days.length == 1
      ? ' on ${days.single}'
      : ' on ${days.sublist(0, days.length - 1).join(', ')} and ${days.last}';
  return 'Every $unit$on';
}

/// "never ends", "until Mar 1" or "after 6 tasks".
String endsLabel(Repeat r, DateTime now) => r.count != null
    ? 'after ${r.count} ${r.count == 1 ? 'task' : 'tasks'}'
    : r.until != null
    ? 'until ${shortDate(r.until!, now)}'
    : 'never ends';

/// The rule sheet's sentence: "Creates a new task every weekday at 09:00."
String ruleSentence(Repeat r, String time) =>
    'Creates a new task ${everyLabel(r).replaceFirst('E', 'e')} at $time.';

/// A list row's last words: "next Thu, Oct 8", "3 left", "until Mar 1",
/// "starts Tue, Jan 5", "paused", "ended Sep 30" (or "ended").
String scheduleNote(RecurringTask s, DateTime now) => switch (s.status) {
  RecurringStatus.ended =>
    s.rule.until == null ? 'ended' : 'ended ${shortDate(s.rule.until!, now)}',
  RecurringStatus.paused => 'paused',
  RecurringStatus.notStarted => 'starts ${dayLabel(s.nextRunAt!, now)}',
  RecurringStatus.active when s.left != null => '${s.left} left',
  RecurringStatus.active when s.rule.until != null =>
    'until ${shortDate(s.rule.until!, now)}',
  RecurringStatus.active =>
    s.nextRunAt == null ? '' : 'next ${dayLabel(s.nextRunAt!, now)}',
};

/// A list row: "Dimas · Every weekday · next Thu, Oct 8".
String scheduleLine(RecurringTask s, DateTime now) => [
  ?s.assigneeName,
  everyLabel(s.rule),
  scheduleNote(s, now),
].where((p) => p.isNotEmpty).join(' · ');

/// A row's right side: "5 tasks", "Not started", "Paused" or "Ended".
String scheduleBadge(RecurringTask s) => switch (s.status) {
  RecurringStatus.notStarted => 'Not started',
  RecurringStatus.paused => 'Paused',
  RecurringStatus.ended => 'Ended',
  RecurringStatus.active =>
    '${s.runCount} ${s.runCount == 1 ? 'task' : 'tasks'}',
};

/// "5 ACTIVE · 1 ENDED": every schedule not ended counts as active.
String scheduleCounts(List<RecurringTask> list) {
  final ended = list.where((s) => s.status == RecurringStatus.ended).length;
  return '${list.length - ended} ACTIVE · $ended ENDED';
}

/// The delete confirm (0024): "Its 1 waiting task is deleted too. The 4
/// finished tasks are kept. This can't be undone."
String deleteConfirm(List<Task> occurrences) {
  String tasks(int n, String what) => '$n $what ${n == 1 ? 'task' : 'tasks'}';
  final waiting = occurrences.where((t) => t.status == TaskStatus.waiting);
  final kept = occurrences.length - waiting.length;
  final done = occurrences.where((t) => t.status == TaskStatus.done).length;
  return [
    if (waiting.isNotEmpty)
      'Its ${tasks(waiting.length, 'waiting')} ${waiting.length == 1 ? 'is' : 'are'} deleted too.',
    if (kept > 0)
      'The ${tasks(kept, kept == done ? 'finished' : 'other')} ${kept == 1 ? 'is' : 'are'} kept.',
    "This can't be undone.",
  ].join(' ');
}

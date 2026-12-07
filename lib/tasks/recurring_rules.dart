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

/// A list row's subtitle (frame `recurring ! setup-list ! schedule-rows`):
/// "Dimas · Every weekday · next Thu, Oct 8", "Budi · Every week on Mon ·
/// next Mon, Oct 12 · 3 left", "Ana · Every month · next Sat, Oct 31 ·
/// until Mar 1", "Eka · Every 2 weeks on Fri · paused since Oct 5", "Citra
/// · Every 3 months · starts Tue, Jan 5", "Eka · Every week on Wed · ended
/// Sep 30".
String scheduleLine(RecurringTask s, DateTime now) => [
  ?s.assigneeName,
  everyLabel(s.rule),
  ...switch (s.status) {
    RecurringStatus.ended => [
      s.rule.until == null ? 'ended' : 'ended ${shortDate(s.rule.until!, now)}',
    ],
    RecurringStatus.paused => [
      s.pausedAt == null
          ? 'paused'
          : 'paused since ${shortDate(s.pausedAt!, now)}',
    ],
    RecurringStatus.notStarted => [
      if (s.nextRunAt != null) 'starts ${dayLabel(s.nextRunAt!, now)}',
    ],
    RecurringStatus.active => [
      if (upcoming(s, now) case final next?) 'next ${dayLabel(next, now)}',
      if (s.left != null) '${s.left} left',
      if (s.rule.until != null) 'until ${shortDate(s.rule.until!, now)}',
    ],
  },
].join(' · ');

/// When the next task is due: the latest one while it is still ahead,
/// else the slot after it, where the next task will fall (no catch-up).
DateTime? upcoming(RecurringTask s, DateTime now) {
  final latest = s.nextRunAt;
  if (latest == null || !latest.isBefore(now)) return latest;
  return nextSlot(s.rule, s.dueTime, latest, now);
}

/// A row's count: "5 tasks", "1 task", or "Not started".
String scheduleCount(RecurringTask s) => s.status == RecurringStatus.notStarted
    ? 'Not started'
    : '${s.runCount} ${s.runCount == 1 ? 'task' : 'tasks'}';

/// The list's summary: "4 RUNNING · 1 PAUSED · 1 ENDED". Not started counts
/// as running, as its badge reads; a zero paused or ended is left out.
String scheduleCounts(List<RecurringTask> list) {
  int count(RecurringStatus s) => list.where((x) => x.status == s).length;
  final paused = count(RecurringStatus.paused);
  final ended = count(RecurringStatus.ended);
  return [
    '${list.length - paused - ended} RUNNING',
    if (paused > 0) '$paused PAUSED',
    if (ended > 0) '$ended ENDED',
  ].join(' · ');
}

/// The create sheet's blue line: "Every week on Mon · 09:00 · never ends".
String ruleSummary(Repeat r, String time, DateTime now) =>
    '${everyLabel(r)} · $time · ${endsLabel(r, now)}';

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

/// "HH:MM" of [d]; 09:00 with none, the frames' default.
String timeOf(DateTime? d) => d == null
    ? '09:00'
    : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// The next date on or after [today] that falls on [day] of its month,
/// clamped to a short month's last day.
DateTime nextDayOfMonth(int day, DateTime today) {
  DateTime on(int y, int m) =>
      DateTime(y, m, day.clamp(1, DateTime(y, m + 1, 0).day));
  final d = on(today.year, today.month);
  return d.isBefore(DateTime(today.year, today.month, today.day))
      ? on(today.year, today.month + 1)
      : d;
}

/// The detail's line under the title (frames `recurring ! detail` and `!
/// paused`): "Next Thu, Oct 8, 09:00 · never ends", "Starts Fri, Oct 16,
/// 09:00 · after 4 tasks", "Paused · no new tasks until started", "Ended".
String detailLine(RecurringTask s, DateTime now) {
  String at(DateTime d) => '${dayLabel(d, now)}, ${timeOf(d)}';
  return switch (s.status) {
    RecurringStatus.paused => 'Paused · no new tasks until started',
    RecurringStatus.ended => 'Ended',
    RecurringStatus.notStarted when s.nextRunAt != null =>
      'Starts ${at(s.nextRunAt!)} · ${endsLabel(s.rule, now)}',
    _ => switch (upcoming(s, now)) {
      final next? => 'Next ${at(next)} · ${endsLabel(s.rule, now)}',
      null => endsLabel(s.rule, now),
    },
  };
}

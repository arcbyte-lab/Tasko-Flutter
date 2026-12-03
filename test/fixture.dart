import 'dart:convert';
import 'dart:io';

import 'package:tasko/tasks/fixture_tasks_api.dart';

/// The exported seed variants (Tasko-API `scripts/variants-sql.ts`): the same
/// cases and ids as staging. Read once per test run.
final _json = File('fixtures/variants.json').readAsStringSync();

/// The parsed fixture, fresh each call.
Map<String, dynamic> fixtureJson() => jsonDecode(_json) as Map<String, dynamic>;

/// A [FixtureTasksApi] for [viewer], with dates counted from [today].
FixtureTasksApi fixtureApi({required DateTime today, String viewer = 'mira'}) =>
    FixtureTasksApi.fromJson(
      jsonDecode(_json) as Map<String, dynamic>,
      today: today,
      viewer: viewer,
    );

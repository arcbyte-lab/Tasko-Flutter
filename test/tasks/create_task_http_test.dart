import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasko/tasks/http_tasks_api.dart';
import 'package:tasko/tasks/models.dart';

/// v2-B21: create sends the proof rule (v2-A15), and leaves it out for none.
void main() {
  test('proofRule goes with the create', () async {
    final sent = <Map<String, dynamic>>[];
    final api = HttpTasksApi(
      't',
      baseUrl: 'http://api',
      client: MockClient((req) async {
        sent.add(jsonDecode(req.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode({
            'id': 9,
            'name': 'x',
            'status': 'waiting',
            'priority': 2,
            'requiredProofType': 'image',
            'personal': false,
          }),
          201,
        );
      }),
    );
    const web = TaskTab(TabKind.project, 1, 'tasko-web');
    final t = await api.createTask(
      web,
      name: 'x',
      priority: Priority.medium,
      proofRule: ProofKind.image,
    );
    await api.createTask(web, name: 'y', priority: Priority.medium);
    expect(sent[0]['proofRule'], 'image');
    expect(sent[1].containsKey('proofRule'), isFalse);
    expect(t.proofRule, ProofKind.image);
  });
}

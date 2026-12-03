import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasko/tasks/http_tasks_api.dart';

/// v2-B16: `POST /projects` sends the picked members (v2-A12), and leaves
/// them out when there are none.
void main() {
  test('members go with the create, as {userId, role}', () async {
    final sent = <Map<String, dynamic>>[];
    final api = HttpTasksApi(
      't',
      baseUrl: 'http://api',
      client: MockClient((req) async {
        sent.add(jsonDecode(req.body) as Map<String, dynamic>);
        return http.Response(
          '{"kind":"project","id":9,"name":"Launch","role":"owner","divisionId":1}',
          201,
        );
      }),
    );
    await api.createProject(
      1,
      'Launch',
      dueDate: DateTime(2026, 11, 2),
      members: [(userId: 3, role: 'person-in-charge')],
    );
    await api.createProject(1, 'Solo');
    expect(sent[0], {
      'divisionId': 1,
      'name': 'Launch',
      'dueDate': '2026-11-02',
      'members': [
        {'userId': 3, 'role': 'person-in-charge'},
      ],
    });
    expect(sent[1], {'divisionId': 1, 'name': 'Solo'});
  });
}

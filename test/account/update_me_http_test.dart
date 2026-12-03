import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasko/tasks/http_tasks_api.dart';

/// v2-B12: `PATCH /me` sends only what changed (v2-A9).
void main() {
  test('sends only the fields given, and reads the new user', () async {
    late http.Request sent;
    final api = HttpTasksApi(
      't',
      baseUrl: 'http://api',
      client: MockClient((req) async {
        sent = req;
        return http.Response(
          '{"id":1,"name":"Mira L","email":"mira@arcbyte.dev","avatar":null,"mustChangePassword":false}',
          200,
        );
      }),
    );
    final user = await api.updateMe(name: 'Mira L');
    expect(sent.method, 'PATCH');
    expect(sent.url.path, '/me');
    expect(jsonDecode(sent.body), {'name': 'Mira L'});
    expect(user.name, 'Mira L');
  });
}

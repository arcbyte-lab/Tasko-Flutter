import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasko/tasks/http_tasks_api.dart';
import 'package:tasko/tasks/models.dart';

/// v2-B17: Info, Edit, Duplicate and Cancel against Tasko-API's routes
/// (v2-A13, v2-A14).
void main() {
  const info = {
    'id': 6,
    'name': 'brand-refresh',
    'status': 'in_progress',
    'description': 'New look.',
    'dueDate': '2026-12-26',
    'division': {'id': 1, 'name': 'tech'},
    'owner': {'id': 2, 'name': 'Ana'},
    'personInCharge': null,
    'memberCount': 4,
    'counts': {'waiting': 3, 'in_progress': 1, 'review': 1, 'done': 1},
  };
  const brand = TaskTab(TabKind.project, 6, 'brand-refresh');

  late List<http.Request> sent;
  HttpTasksApi api() {
    sent = [];
    return HttpTasksApi(
      't',
      baseUrl: 'http://api',
      client: MockClient((req) async {
        sent.add(req);
        if (req.url.path.endsWith('/clone')) {
          return http.Response(
            '{"kind":"project","id":7,"name":"copy","role":"owner","divisionId":1}',
            201,
          );
        }
        return http.Response(jsonEncode(info), 200);
      }),
    );
  }

  test('Info reads every field', () async {
    final i = await api().projectInfo(brand);
    expect(sent.single.url.path, '/projects/6');
    expect(i.status, ProjectStatus.inProgress);
    expect(i.dueDate, DateTime(2026, 12, 26));
    expect(i.divisionName, 'tech');
    expect(i.owner?.name, 'Ana');
    expect(i.personInCharge, isNull);
    expect(i.counts[TaskStatus.inProgress], 1);
    expect((i.done, i.total), (1, 6));
  });

  test('Edit sends only what changed, and can clear the due date', () async {
    final a = api();
    await a.updateProject(brand, name: 'Brand');
    await a.updateProject(brand, clearDueDate: true);
    expect(sent[0].method, 'PATCH');
    expect(jsonDecode(sent[0].body), {'name': 'Brand'});
    expect(jsonDecode(sent[2].body), {'dueDate': null});
  });

  test('Duplicate and Cancel hit their routes', () async {
    final a = api();
    final copy = await a.duplicateProject(
      brand,
      name: 'copy',
      dueDate: DateTime(2027, 1, 5),
      copy: CopyMode.assignees,
    );
    await a.cancelProject(brand);
    expect(copy.id, 7);
    expect(sent[0].url.path, '/projects/6/clone');
    expect(jsonDecode(sent[0].body), {
      'name': 'copy',
      'dueDate': '2027-01-05',
      'copy': 'assignees',
    });
    expect((sent[1].method, sent[1].url.path), ('POST', '/projects/6/cancel'));
  });

  test("a member carries their division (v2-B18)", () async {
    final a = HttpTasksApi(
      't',
      baseUrl: 'http://api',
      client: MockClient(
        (_) async => http.Response(
          '[{"user":{"id":3,"name":"Budi"},"role":"member","division":"tech"},'
          '{"user":{"id":9,"name":"Hana"},"role":"viewer","division":null}]',
          200,
        ),
      ),
    );
    final members = await a.membersOf(brand);
    expect(members.map((m) => m.division), ['tech', null]);
  });
}

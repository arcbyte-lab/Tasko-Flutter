import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tasko/tasks/http_tasks_api.dart';
import 'package:tasko/tasks/models.dart';

/// Shapes as Tasko-API's `toTask` writes them.
const _row = {
  'id': 7,
  'name': 'Upload screenshots',
  'status': 'inProgress',
  'priority': 4,
  'dueDate': '2026-10-09T10:00:00Z',
  'description': null,
  'assigneeId': 1,
  'creatorId': 2,
  'requiredProofType': 'image',
  'personal': false,
  'code': 'TW-0007',
  'parentId': null,
  'completedAt': null,
};

void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) reply;
  var unauthorized = 0;

  HttpTasksApi api() => HttpTasksApi(
    'tok',
    baseUrl: 'https://api.test',
    onUnauthorized: () => unauthorized++,
    client: MockClient((req) async {
      sent.add(req);
      return reply(req);
    }),
  );

  setUp(() {
    sent = [];
    unauthorized = 0;
  });

  test('reads what a notification points at (v2-A8)', () async {
    reply = (_) => http.Response(
      jsonEncode([
        {
          'id': 'n1',
          'text': 'Ana assigned you Fix login redirect',
          'createdAt': '2026-10-07T03:00:00Z',
          'actor': {'id': 2, 'name': 'Ana'},
          'readAt': null,
          'taskId': 5,
          'projectId': null,
        },
        {
          'id': 'n2',
          'text': 'Ana added you to tasko-app',
          'createdAt': '2026-10-06T03:00:00Z',
          'actor': {'id': 2, 'name': 'Ana'},
          'readAt': '2026-10-06T04:00:00Z',
          'taskId': null,
          'projectId': 2,
        },
      ]),
      200,
    );
    final list = await api().notifications();
    expect(list.map((n) => (n.taskId, n.projectId)), [(5, null), (null, 2)]);
    expect(list.first.markRead(DateTime(2026, 10, 7)).taskId, 5);
  });

  test(
    'reads the discussion list with its unread count and marks one read',
    () async {
      reply = (req) => req.method == 'GET'
          ? http.Response(
              jsonEncode({
                'unread': 1,
                'discussions': [
                  {
                    'taskId': 5,
                    'code': 'TW-0041',
                    'name': 'Fix login redirect',
                    'tab': {'kind': 'project', 'id': 2, 'name': 'tasko-web'},
                    'last': {
                      'author': {'id': 3, 'name': 'Budi'},
                      'body': '',
                      'createdAt': '2026-10-07T09:15:00Z',
                    },
                    'unread': 2,
                  },
                ],
              }),
              200,
            )
          : http.Response('', 204);
      final list = await api().discussions(query: 'log in');
      expect(
        sent.single.url.toString(),
        'https://api.test/discussions?q=log+in',
      );
      expect(list.unread, 1);
      expect(list.discussions.single.code, 'TW-0041');
      expect(list.discussions.single.lastAuthor.name, 'Budi');
      expect(list.discussions.single.unread, 2);

      await api().markDiscussionRead(
        const Task(id: 5, name: 'x', status: TaskStatus.waiting),
      );
      expect(sent.last.method, 'POST');
      expect(sent.last.url.path, '/discussions/5/read');
    },
  );

  test('reads a task and sends a proof link with the tick', () async {
    reply = (_) =>
        http.Response(jsonEncode({..._row, 'status': 'review'}), 200);
    final task = await api().setStatus(
      const Task(id: 7, name: 'x', status: TaskStatus.inProgress),
      TaskStatus.review,
      proofUrl: 'https://example.com/a.png',
    );

    final req = sent.single;
    expect(req.method, 'PATCH');
    expect(req.url.toString(), 'https://api.test/tasks/7/status');
    expect(req.headers['authorization'], 'Bearer tok');
    expect(jsonDecode(req.body), {
      'status': 'review',
      'proofUrl': 'https://example.com/a.png',
    });
    expect(task.status, TaskStatus.review);
    expect(task.priority, Priority.urgent);
    expect(task.dueDate, DateTime.utc(2026, 10, 9, 10).toLocal());
    expect(task.code, 'TW-0007');
    expect(task.creatorId, 2);
  });

  test('priority goes out as 1–4; personal tasks have no assignee', () async {
    reply = (_) => http.Response(jsonEncode({..._row, 'personal': true}), 200);
    await api().updateTask(
      const Task(
        id: 3,
        name: 'Book dentist',
        status: TaskStatus.todo,
        priority: Priority.low,
        personal: true,
      ),
    );
    expect(sent.single.url.path, '/personal-tasks/3');
    expect(jsonDecode(sent.single.body), {
      'name': 'Book dentist',
      'description': null,
      'priority': 1,
      'dueDate': null,
    });
  });

  test('an error carries the server message; 401 logs out', () async {
    reply = (_) => http.Response('Only the assignee can change this task', 403);
    await expectLater(
      api().setStatus(_task, TaskStatus.done),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Only the assignee can change this task',
        ),
      ),
    );
    expect(unauthorized, 0);

    reply = (_) => http.Response('Unauthorized', 401);
    await expectLater(api().me(), throwsA(isA<ApiException>()));
    expect(unauthorized, 1);
  });

  test('reads mustChangePassword', () async {
    reply = (_) => http.Response(
      jsonEncode({
        'id': 1,
        'name': 'Mira',
        'email': 'mira@arcbyte.dev',
        'mustChangePassword': true,
      }),
      200,
    );
    expect((await api().me()).mustChangePassword, isTrue);
  });

  test('reads v2 fields: proof rule, avatar, project status '
      '(v2-B1)', () async {
    reply = (_) => http.Response(jsonEncode(_row), 200);
    final task = await api().setStatus(
      const Task(id: 7, name: 'x', status: TaskStatus.waiting),
      TaskStatus.inProgress,
    );
    expect(task.proofRule, ProofKind.image);

    reply = (_) => http.Response(
      jsonEncode({'id': 1, 'name': 'Mira', 'avatar': 'avatars/mira.png'}),
      200,
    );
    expect((await api().me()).avatar, 'avatars/mira.png');

    reply = (_) => http.Response(
      jsonEncode([
        {
          'kind': 'project',
          'id': 4,
          'name': 'legacy-cms',
          'status': 'cancelled',
        },
        {
          'kind': 'project',
          'id': 1,
          'name': 'tasko-web',
          'status': 'in_progress',
        },
        {'kind': 'division', 'id': 1, 'name': 'tech'},
      ]),
      200,
    );
    final tabs = await api().myTabs();
    expect(tabs.map((t) => t.status), [
      ProjectStatus.cancelled,
      ProjectStatus.inProgress,
      null,
    ]);
    expect(tabs.map((t) => t.cancelled), [true, false, false]);
  });

  test('an unknown proof rule from the server reads as none', () async {
    reply = (_) =>
        http.Response(jsonEncode({..._row, 'requiredProofType': 'photo'}), 200);
    final task = await api().setStatus(
      const Task(id: 7, name: 'x', status: TaskStatus.waiting),
      TaskStatus.inProgress,
    );
    expect(task.proofRule, isNull);
  });

  group('session (v2-B3)', () {
    var mustChange = 0;
    HttpTasksApi session() => HttpTasksApi(
      'tok',
      baseUrl: 'https://api.test',
      onUnauthorized: () => unauthorized++,
      onPasswordChangeRequired: () => mustChange++,
      client: MockClient((req) async {
        sent.add(req);
        return reply(req);
      }),
    );
    setUp(() => mustChange = 0);

    test('changePassword sends current and new', () async {
      reply = (_) => http.Response('', 204);
      await session().changePassword('password', 'new-password');
      expect(sent.single.method, 'POST');
      expect(sent.single.url.toString(), 'https://api.test/me/password');
      expect(jsonDecode(sent.single.body), {
        'current': 'password',
        'new': 'new-password',
      });
    });

    test('a wrong current password throws its message and does not log '
        'out', () async {
      reply = (_) => http.Response('The current password is wrong', 401);
      await expectLater(
        session().changePassword('nope', 'new-password'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 401)
              .having((e) => e.message, 'message', contains('wrong')),
        ),
      );
      expect(unauthorized, 0);
    });

    test('403 password_change_required calls the hook and throws with the '
        'code', () async {
      reply = (_) =>
          http.Response(jsonEncode({'error': 'password_change_required'}), 403);
      await expectLater(
        session().myTabs(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'password_change_required',
          ),
        ),
      );
      expect(mustChange, 1);
      expect(unauthorized, 0);
    });

    test('a plain 403 does not', () async {
      reply = (_) => http.Response('Only the owner can do that', 403);
      await expectLater(session().myTabs(), throwsA(isA<ApiException>()));
      expect(mustChange, 0);
    });

    test('any other 401 still logs out', () async {
      reply = (_) => http.Response('Unauthorized', 401);
      await expectLater(session().myTabs(), throwsA(isA<ApiException>()));
      expect(unauthorized, 1);
    });
  });

  test('tabs carry the viewer’s role', () async {
    reply = (_) => http.Response(
      jsonEncode([
        {'kind': 'private', 'id': 0, 'name': 'private', 'role': null},
        {'kind': 'project', 'id': 2, 'name': 'tasko-web', 'role': 'owner'},
      ]),
      200,
    );
    final tabs = await api().myTabs();
    expect(tabs.map((t) => t.role), [null, 'owner']);
  });

  test('creates a project; its due date goes out as the local day', () async {
    reply = (_) => http.Response(
      jsonEncode({
        'kind': 'project',
        'id': 9,
        'name': 'Launch',
        'role': 'owner',
      }),
      201,
    );
    final tab = await api().createProject(
      1,
      'Launch',
      dueDate: DateTime(2026, 12, 31),
    );

    final req = sent.single;
    expect(
      (req.method, req.url.toString()),
      ('POST', 'https://api.test/projects'),
    );
    expect(jsonDecode(req.body), {
      'divisionId': 1,
      'name': 'Launch',
      'dueDate': '2026-12-31',
    });
    expect((tab.kind, tab.id, tab.role), (TabKind.project, 9, 'owner'));
  });

  test('searches users with an encoded query', () async {
    reply = (_) => http.Response(
      jsonEncode([
        {'id': 3, 'name': 'Budi', 'email': 'budi@arcbyte.dev'},
      ]),
      200,
    );
    final users = await api().searchUsers('budi & co');
    expect(sent.single.url.toString(), 'https://api.test/users?q=budi+%26+co');
    expect(users.single.email, 'budi@arcbyte.dev');
  });

  test('adds, re-roles and removes members', () async {
    const project = TaskTab(TabKind.project, 2, 'tasko-web');
    const budi = {
      'user': {'id': 3, 'name': 'Budi'},
      'role': 'viewer',
    };
    reply = (_) => http.Response(jsonEncode(budi), 200);

    final added = await api().addMember(project, 3, role: 'viewer');
    final changed = await api().setMemberRole(project, 3, 'viewer');
    reply = (_) => http.Response('', 204);
    await api().removeMember(project, 3);

    expect(
      [for (final r in sent) '${r.method} ${r.url.path}'],
      [
        'POST /projects/2/members',
        'PATCH /projects/2/members/3',
        'DELETE /projects/2/members/3',
      ],
    );
    expect(jsonDecode(sent[0].body), {'userId': 3, 'role': 'viewer'});
    expect(jsonDecode(sent[1].body), {'role': 'viewer'});
    expect((added.user.name, added.role), ('Budi', 'viewer'));
    expect(changed.role, 'viewer');
  });

  test(
    'reads and writes recurring tasks as v2-A24 sends them (0024)',
    () async {
      final schedule = {
        'id': 3,
        'divisionId': 1,
        'name': 'Standup notes',
        'note': null,
        'priority': 2,
        'proofRule': 'link',
        'creatorId': 2,
        'assignee': {'id': 3, 'name': 'Budi'},
        'rule': {
          'frequency': 'weekly',
          'every': 2,
          'weekdays': [1, 4],
          'dueTime': '09:00',
          'endsOn': null,
          'endsAfter': 6,
        },
        'status': 'notStarted',
        'nextRunAt': '2026-10-12T02:00:00Z',
        'runCount': 0,
        'left': 6,
        'pausedAt': null,
      };
      reply = (req) => switch ((req.method, req.url.path)) {
        ('GET', '/divisions/1/recurring') => http.Response(
          jsonEncode({
            'canManage': true,
            'schedules': [schedule],
          }),
          200,
        ),
        ('GET', '/recurring/3') => http.Response(
          jsonEncode({
            ...schedule,
            'canManage': false,
            'occurrences': [_row],
          }),
          200,
        ),
        ('DELETE', _) => http.Response('', 204),
        _ => http.Response(jsonEncode({...schedule, 'status': 'paused'}), 200),
      };
      const tech = TaskTab(TabKind.division, 1, 'tech');
      final list = await api().recurringFor(tech);
      final s = list.schedules.single;
      expect(list.canManage, isTrue);
      expect(
        (s.status, s.assigneeName, s.dueTime, s.left),
        (RecurringStatus.notStarted, 'Budi', '09:00', 6),
      );
      expect((s.rule.unit, s.rule.every), (RepeatUnit.week, 2));
      expect(s.rule.weekdays, [1, 4]);
      expect(s.nextRunAt, DateTime.utc(2026, 10, 12, 2).toLocal());

      final one = await api().recurringTask(3);
      expect((one.canManage, one.occurrences.single.id), (false, _row['id']));

      await api().createRecurring(
        tech,
        name: 'Standup notes',
        priority: Priority.medium,
        rule: Repeat(
          every: 2,
          weekdays: const [1, 4],
          until: DateTime(2026, 12, 31),
        ),
        dueTime: '09:00',
        startsOn: DateTime(2026, 10, 12, 9),
      );
      expect(sent.last.url.path, '/divisions/1/recurring');
      expect(jsonDecode(sent.last.body)['rule'], {
        'frequency': 'weekly',
        'every': 2,
        'weekdays': [1, 4],
        'dueTime': '09:00',
        'endsOn': '2026-12-31',
        'endsAfter': null,
        'startsOn': '2026-10-12',
      });

      expect((await api().pauseRecurring(3)).status, RecurringStatus.paused);
      await api().startRecurring(3);
      await api().stopRecurring(3);
      await api().updateRecurring(s);
      await api().deleteRecurring(3);
      expect(
        [for (final r in sent.skip(3)) '${r.method} ${r.url.path}'],
        [
          'POST /recurring/3/pause',
          'POST /recurring/3/start',
          'POST /recurring/3/stop',
          'PATCH /recurring/3',
          'DELETE /recurring/3',
        ],
      );
      expect(jsonDecode(sent[6].body)['rule']['endsAfter'], 6);
    },
  );

  test(
    'Task Detail reads canViewLog, false when the server leaves it out',
    () async {
      Map<String, Object?> detail([bool? log]) => {
        'tab': {'kind': 'project', 'id': 1, 'name': 'tasko-app'},
        'subtasks': [],
        'comments': [],
        'assignee': null,
        'proof': null,
        'canReview': false,
        'canArchive': false,
        'canRequestExtension': false,
        'canViewLog': ?log,
      };
      reply = (_) => http.Response(jsonEncode(detail(true)), 200);
      expect((await api().detail(_task)).canViewLog, isTrue);
      reply = (_) => http.Response(jsonEncode(detail()), 200);
      expect((await api().detail(_task)).canViewLog, isFalse);
    },
  );
  test(
    'Task Detail reads every proof, none when the server has no list',
    () async {
      Map<String, Object?> proof(String url) => {
        'url': url,
        'author': {'id': 1, 'name': 'Mira'},
        'createdAt': '2026-10-09T10:00:00Z',
      };
      final base = {
        'tab': {'kind': 'project', 'id': 1, 'name': 'tasko-app'},
        'subtasks': [],
        'comments': [],
        'assignee': null,
        'proof': proof('https://b'),
        'canReview': false,
        'canArchive': false,
        'canRequestExtension': false,
      };
      reply = (_) => http.Response(
        jsonEncode({
          ...base,
          'proofs': [proof('https://b'), proof('https://a')],
        }),
        200,
      );
      final d = await api().detail(_task);
      expect(d.proofs.map((p) => p.url), ['https://b', 'https://a']);
      reply = (_) => http.Response(jsonEncode(base), 200);
      expect((await api().detail(_task)).proofs, isEmpty);
    },
  );

  test("v2-A17: each review, the reviewers, and a file's name", () async {
    reply = (_) => http.Response(
      jsonEncode({
        'tab': {'kind': 'project', 'id': 1, 'name': 'tasko-web'},
        'subtasks': [],
        'comments': [],
        'assignee': null,
        'proof': null,
        'proofs': [
          {
            'url': 'https://b',
            'kind': 'file',
            'fileName': 'deck.pdf',
            'size': 2048,
            'author': {'id': 3, 'name': 'Budi'},
            'createdAt': '2026-10-09T10:00:00Z',
            'review': {
              'state': 'pending',
              'note': null,
              'by': null,
              'at': null,
            },
          },
          {
            'url': 'https://a',
            'kind': 'link',
            'fileName': null,
            'size': null,
            'author': {'id': 3, 'name': 'Budi'},
            'createdAt': '2026-10-08T10:00:00Z',
            'review': {
              'state': 'declined',
              'note': 'Private link',
              'by': {'id': 2, 'name': 'Ana'},
              'at': '2026-10-08T11:00:00Z',
            },
          },
        ],
        'reviewers': [
          {'id': 2, 'name': 'Ana'},
          {'id': 1, 'name': 'Mira'},
        ],
        'canReview': false,
        'canArchive': false,
        'canRequestExtension': false,
      }),
      200,
    );
    final d = await api().detail(_task);
    expect(d.proofs.map((p) => p.review), [
      ProofReview.waiting,
      ProofReview.rejected,
    ]);
    expect(d.proofs.first.fileName, 'deck.pdf');
    expect(d.proofs.first.size, 2048);
    expect(d.proofs.last.note, 'Private link');
    expect(d.proofs.last.reviewer?.name, 'Ana');
    expect(d.reviewers.map((u) => u.name), ['Ana', 'Mira']);
  });

  test(
    'sub-tasks: add with an assignee, rename, delete; edit sends the proof rule',
    () async {
      reply = (req) => req.method == 'DELETE'
          ? http.Response('', 204)
          : http.Response(jsonEncode(_row), 200);
      final parent = _task;
      const sub = Task(
        id: 9,
        name: 's',
        status: TaskStatus.waiting,
        parentId: 7,
      );
      await api().createSubtask(parent, 'Check', assigneeId: 4);
      await api().updateSubtask(parent, sub, 'Check twice');
      await api().deleteSubtask(parent, sub);
      await api().updateTask(_task.copyWith(proofRule: () => ProofKind.image));
      expect(sent.map((r) => '${r.method} ${r.url.path}'), [
        'POST /tasks/7/subtasks',
        'PATCH /tasks/7/subtasks/9',
        'DELETE /tasks/7/subtasks/9',
        'PATCH /tasks/7',
      ]);
      expect(jsonDecode(sent[0].body), {'name': 'Check', 'assigneeId': 4});
      expect(jsonDecode(sent[1].body), {'name': 'Check twice'});
      expect(jsonDecode(sent[3].body)['proofRule'], 'image');
    },
  );
}

const _task = Task(id: 7, name: 'x', status: TaskStatus.inProgress);

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'tasks_api.dart';

/// Tasko-API's address. Point a debug build at a local `wrangler dev` with
/// `--dart-define=API_URL=http://10.0.2.2:8787`.
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'https://tasko-api.vidtandjung.workers.dev',
);

/// A non-2xx answer. The server's message is plain text, meant for the user.
class ApiException implements Exception {
  const ApiException(this.status, this.message, {this.code});

  final int status;
  final String message;

  /// The server's machine-readable `error`, when it sends one
  /// (`password_change_required`, v2-A4).
  final String? code;

  @override
  String toString() => message;
}

/// `POST /auth/login`: a 30-day bearer token and the user.
Future<(String, User)> login(
  String email,
  String password, {
  http.Client? client,
  String baseUrl = apiUrl,
}) async {
  final c = client ?? http.Client();
  final res = await c.post(
    Uri.parse('$baseUrl/auth/login'),
    headers: {'content-type': 'application/json'},
    body: jsonEncode({'email': email, 'password': password}),
  );
  if (client == null) c.close();
  if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
  final json = jsonDecode(res.body) as Map<String, dynamic>;
  return (json['token'] as String, _user(json['user']));
}

/// [TasksApi] over Tasko-API's routes. Every call carries [token]; a 401
/// (expired or logged out elsewhere) calls [onUnauthorized] before throwing.
class HttpTasksApi implements TasksApi {
  HttpTasksApi(
    this.token, {
    http.Client? client,
    this.baseUrl = apiUrl,
    this.onUnauthorized,
    this.onPasswordChangeRequired,
  }) : _client = client ?? http.Client();

  final String token;
  final String baseUrl;
  final void Function()? onUnauthorized;

  /// A 403 `password_change_required` (v2-A4): the user must change their
  /// password before anything else answers.
  final void Function()? onPasswordChangeRequired;
  final http.Client _client;

  /// [logOutOn401] is false where a 401 means a wrong password, not an
  /// expired login.
  Future<dynamic> _send(
    String method,
    String path, [
    Object? body,
    bool logOutOn401 = true,
  ]) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['content-type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final res = await http.Response.fromStream(await _client.send(req));
    if (res.statusCode == 401 && logOutOn401) onUnauthorized?.call();
    final code = _errorCode(res.body);
    if (res.statusCode == 403 && code == 'password_change_required') {
      onPasswordChangeRequired?.call();
    }
    if (res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body, code: code);
    }
    return res.body.isEmpty ? null : jsonDecode(res.body);
  }

  Future<dynamic> _get(String path) => _send('GET', path);

  String _tabPath(TaskTab tab) => '/tabs/${tab.kind.name}/${tab.id}';

  /// `/tasks/:id` or `/personal-tasks/:id`.
  String _taskPath(Task t) =>
      '/${t.personal ? 'personal-tasks' : 'tasks'}/${t.id}';

  /// `POST /auth/logout`: ends this token on the server.
  Future<void> logout() => _send('POST', '/auth/logout');

  @override
  Future<void> changePassword(String current, String newPassword) => _send(
    'POST',
    '/me/password',
    {'current': current, 'new': newPassword},
    false,
  );

  @override
  Future<User> me() async => _user(await _get('/me'));

  @override
  Future<User> updateMe({String? name, String? email}) async =>
      _user(await _send('PATCH', '/me', {'name': ?name, 'email': ?email}));

  @override
  Future<List<TaskTab>> myTabs() async => [
    for (final t in await _get('/tabs')) _tab(t),
  ];

  @override
  Future<List<Task>> tasksFor(TaskTab tab) async => [
    for (final t in await _get('${_tabPath(tab)}/tasks')) _task(t),
  ];

  @override
  Future<Task> setStatus(
    Task task,
    TaskStatus status, {
    String? proofUrl,
  }) async => _task(
    await _send('PATCH', '${_taskPath(task)}/status', {
      'status': status.name,
      'proofUrl': ?proofUrl,
    }),
  );

  @override
  Future<List<Member>> membersOf(TaskTab tab) async => [
    for (final m in await _get('${_tabPath(tab)}/members')) _member(m),
  ];

  @override
  Future<Task> createTask(
    TaskTab tab, {
    required String name,
    String? description,
    required Priority priority,
    DateTime? dueDate,
    int? assigneeId,
    ProofKind? proofRule,
    Repeat? repeat,
  }) async => _task(
    await _send('POST', '${_tabPath(tab)}/tasks', {
      'name': name,
      'description': description,
      'priority': priority.level,
      'dueDate': _date(dueDate),
      'assigneeId': ?assigneeId,
      'proofRule': ?proofRule?.name,
      'repeat': ?_repeatJson(repeat),
    }),
  );

  @override
  Future<Task> updateTask(Task task) async => _task(
    await _send('PATCH', _taskPath(task), {
      'name': task.name,
      'description': task.description,
      'priority': task.priority.level,
      'dueDate': _date(task.dueDate),
      if (!task.personal) 'assigneeId': task.assigneeId,
      if (!task.personal) 'repeat': _repeatJson(task.repeat),
      if (!task.personal) 'proofRule': task.proofRule?.name,
    }),
  );

  @override
  Future<TaskDetail> detail(Task task) async {
    final json = await _get('${_taskPath(task)}/detail');
    final proof = json['proof'];
    // v2-A17: `review` is {state: pending | approved | declined, note, by}.
    Proof toProof(Map<String, dynamic> p) {
      final r = p['review'] as Map<String, dynamic>? ?? const {};
      return Proof(
        url: p['url'] as String,
        author: _user(p['author']),
        createdAt: _time(p['createdAt'])!,
        kind: ProofKind.fromName(p['kind']) ?? ProofKind.link,
        review: switch (r['state']) {
          'approved' => ProofReview.approved,
          'declined' => ProofReview.rejected,
          _ => ProofReview.waiting,
        },
        note: r['note'] as String?,
        reviewer: r['by'] == null ? null : _user(r['by']),
        fileName: p['fileName'] as String?,
        size: p['size'] as int?,
      );
    }

    return TaskDetail(
      tab: _tab(json['tab']),
      subtasks: [for (final t in json['subtasks']) _task(t)],
      comments: [for (final c in json['comments']) _comment(c)],
      assignee: json['assignee'] == null ? null : _user(json['assignee']),
      proof: proof == null ? null : toProof(proof),
      proofs: [for (final p in json['proofs'] ?? const []) toProof(p)],
      pendingExtension: _time(json['pendingExtension']),
      reviewers: [for (final u in json['reviewers'] ?? const []) _user(u)],
      canReview: json['canReview'] as bool,
      canArchive: json['canArchive'] as bool,
      canRequestExtension: json['canRequestExtension'] as bool,
      canRepeat: json['canRepeat'] as bool? ?? false,
      canViewLog: json['canViewLog'] as bool? ?? false,
      readOnly: json['readOnly'] as bool? ?? false,
    );
  }

  @override
  Future<Task> createSubtask(
    Task parent,
    String name, {
    int? assigneeId,
  }) async => _task(
    await _send('POST', '${_taskPath(parent)}/subtasks', {
      'name': name,
      'assigneeId': ?assigneeId,
    }),
  );

  @override
  Future<Task> updateSubtask(
    Task parent,
    Task sub,
    String name, {
    int? assigneeId,
  }) async => _task(
    await _send('PATCH', '${_taskPath(parent)}/subtasks/${sub.id}', {
      'name': name,
      'assigneeId': ?assigneeId,
    }),
  );

  @override
  Future<void> deleteSubtask(Task parent, Task sub) =>
      _send('DELETE', '${_taskPath(parent)}/subtasks/${sub.id}', null);

  @override
  Future<Comment> addComment(Task task, String body) async => _comment(
    await _send('POST', '${_taskPath(task)}/comments', {'body': body}),
  );

  @override
  Future<Task> review(
    Task task, {
    required bool approve,
    String? reason,
  }) async => _task(
    await _send('POST', '/tasks/${task.id}/reviews', {
      'approve': approve,
      'reason': ?reason,
    }),
  );

  @override
  Future<void> archiveTask(Task task) =>
      _send('POST', '/tasks/${task.id}/archive', {});

  @override
  Future<void> requestExtension(Task task, DateTime newDue, String reason) =>
      _send('POST', '/tasks/${task.id}/deadline-requests', {
        'newDue': _date(newDue),
        'reason': reason,
      });

  @override
  Future<DiscussionList> discussions({String query = ''}) async {
    final json = await _get(
      '/discussions?q=${Uri.encodeQueryComponent(query)}',
    );
    return DiscussionList([
      for (final d in json['discussions'])
        Discussion(
          taskId: d['taskId'] as int,
          code: d['code'] as String?,
          name: d['name'] as String,
          tabName: d['tab']['name'] as String,
          lastAuthor: _user(d['last']['author']),
          lastBody: d['last']['body'] as String,
          lastAt: _time(d['last']['createdAt'])!,
          unread: d['unread'] as int,
          readOnly: d['readOnly'] as bool? ?? false,
        ),
    ], json['unread'] as int);
  }

  @override
  Future<void> markDiscussionRead(Task task) =>
      _send('POST', '/discussions/${task.id}/read', {});

  @override
  Future<List<AppNotification>> notifications() async => [
    for (final n in await _get('/notifications'))
      AppNotification(
        id: n['id'] as String,
        text: n['text'] as String,
        createdAt: _time(n['createdAt'])!,
        actor: n['actor'] == null ? null : _user(n['actor']),
        readAt: _time(n['readAt']),
        taskId: n['taskId'] as int?,
        projectId: n['projectId'] as int?,
      ),
  ];

  @override
  Future<void> markRead(String notificationId) =>
      _send('POST', '/notifications/$notificationId/read');

  @override
  Future<void> markAllRead() => _send('POST', '/notifications/read-all');

  /// `projects.due_date` is a day, so it goes out as the local `YYYY-MM-DD`.
  @override
  Future<TaskTab> createProject(
    int divisionId,
    String name, {
    String? description,
    DateTime? dueDate,
    List<NewMember> members = const [],
  }) async => _tab(
    await _send('POST', '/projects', {
      'divisionId': divisionId,
      'name': name,
      'description': ?description,
      'dueDate': ?dueDate?.toIso8601String().substring(0, 10),
      if (members.isNotEmpty)
        'members': [
          for (final m in members) {'userId': m.userId, 'role': m.role},
        ],
    }),
  );

  @override
  Future<ProjectInfo> projectInfo(TaskTab project) async =>
      _projectInfo(await _get('/projects/${project.id}'));

  @override
  Future<ProjectInfo> updateProject(
    TaskTab project, {
    String? name,
    String? description,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) async {
    await _send('PATCH', '/projects/${project.id}', {
      'name': ?name,
      'description': ?description,
      if (clearDueDate)
        'dueDate': null
      else
        'dueDate': ?dueDate?.toIso8601String().substring(0, 10),
    });
    return projectInfo(project);
  }

  @override
  Future<TaskTab> duplicateProject(
    TaskTab project, {
    required String name,
    String? description,
    DateTime? dueDate,
    required CopyMode copy,
  }) async => _tab(
    await _send('POST', '/projects/${project.id}/clone', {
      'name': name,
      'description': ?description,
      'dueDate': ?dueDate?.toIso8601String().substring(0, 10),
      'copy': copy.name,
    }),
  );

  @override
  Future<void> cancelProject(TaskTab project) =>
      _send('POST', '/projects/${project.id}/cancel');

  @override
  Future<List<User>> searchUsers(String q) async => [
    for (final u in await _get('/users?q=${Uri.encodeQueryComponent(q)}'))
      _user(u),
  ];

  @override
  Future<Member> addMember(
    TaskTab project,
    int userId, {
    String role = 'member',
  }) async => _member(
    await _send('POST', '/projects/${project.id}/members', {
      'userId': userId,
      'role': role,
    }),
  );

  @override
  Future<Member> setMemberRole(
    TaskTab project,
    int userId,
    String role,
  ) async => _member(
    await _send('PATCH', '/projects/${project.id}/members/$userId', {
      'role': role,
    }),
  );

  @override
  Future<void> removeMember(TaskTab project, int userId) =>
      _send('DELETE', '/projects/${project.id}/members/$userId');

  @override
  Future<List<RepeatingSeries>> repeatingFor(TaskTab division) async => [
    for (final s in await _get('/divisions/${division.id}/repeating'))
      RepeatingSeries(
        _task(s['task']),
        [for (final r in s['recent']) r['onTime'] as bool],
        rule: repeatFromJson(s['rule']),
        ended: s['ended'] as bool? ?? false,
      ),
  ];

  @override
  Future<List<Occurrence>> seriesHistory(int seriesId) async => [
    for (final o in await _get('/series/$seriesId')) _occurrence(o),
  ];

  @override
  Future<void> deleteSeries(int seriesId) =>
      _send('DELETE', '/series/$seriesId');

  @override
  Future<Task> task(int id) async => _task(await _get('/tasks/$id'));

  @override
  Future<({List<MediaFolder> projects, List<MediaFolder> divisions})>
  mediaFolders() async {
    final json = await _get('/media/folders');
    return (
      projects: [for (final f in json['projects']) _folder(f)],
      divisions: [for (final f in json['divisions']) _folder(f)],
    );
  }

  @override
  Future<List<TaskFolder>> taskFolders(MediaFolder folder) async {
    final json = await _get('/media/folders/${folder.kind.name}/${folder.id}');
    return [
      for (final t in json['tasks'])
        TaskFolder(
          taskId: t['taskId'] as int,
          code: t['code'] as String?,
          name: t['name'] as String,
          files: t['files'] as int,
          lastUpdated: _time(t['lastUpdated']),
        ),
    ];
  }

  @override
  Future<List<MediaFile>> mediaFiles(int taskId) async {
    final json = await _get('/media/tasks/$taskId/files');
    return [
      for (final f in json['files'])
        MediaFile(
          id: f['id'] as String,
          name: f['name'] as String,
          type: MediaType.values.byName(f['type'] as String),
          size: f['size'] as int?,
          mime: f['mime'] as String?,
          width: f['width'] as int?,
          height: f['height'] as int?,
          url: f['url'] as String,
          uploadedAt: _time(f['uploadedAt']),
          uploader: _user(f['uploader']),
        ),
    ];
  }
}

/// The server speaks UTC ISO 8601; the app works in local time.
DateTime? _time(Object? s) =>
    s == null ? null : DateTime.parse(s as String).toLocal();

String? _date(DateTime? d) => d?.toUtc().toIso8601String();

User _user(dynamic j) => User(
  id: j['id'] as int,
  name: j['name'] as String,
  email: j['email'] as String?,
  avatar: j['avatar'] as String?,
  mustChangePassword: j['mustChangePassword'] as bool? ?? false,
);

MediaFolder _folder(dynamic j) => MediaFolder(
  kind: TabKind.values.byName(j['kind'] as String),
  id: j['id'] as int,
  name: j['name'] as String,
  division: j['division'] as String?,
  files: j['files'] as int,
  lastUpdated: _time(j['lastUpdated']),
);

TaskTab _tab(dynamic j) => TaskTab(
  TabKind.values.byName(j['kind'] as String),
  j['id'] as int,
  j['name'] as String,
  role: j['role'] as String?,
  divisionId: j['divisionId'] as int?,
  status: _projectStatus(j['status']),
);

/// `in_progress` → [ProjectStatus.inProgress]; null when absent or unknown.
ProjectStatus? _projectStatus(Object? s) => s is String
    ? ProjectStatus.values.asNameMap()[s.replaceAllMapped(
        RegExp(r'_(\w)'),
        (m) => m[1]!.toUpperCase(),
      )]
    : null;

ProjectInfo _projectInfo(dynamic j) {
  User? person(dynamic p) => p == null ? null : _user(p);
  final counts = j['counts'] as Map<String, dynamic>;
  return ProjectInfo(
    id: j['id'] as int,
    name: j['name'] as String,
    status: _projectStatus(j['status']) ?? ProjectStatus.inProgress,
    description: j['description'] as String?,
    dueDate: j['dueDate'] == null
        ? null
        : DateTime.parse(j['dueDate'] as String),
    divisionName: j['division']['name'] as String,
    owner: person(j['owner']),
    personInCharge: person(j['personInCharge']),
    memberCount: j['memberCount'] as int,
    counts: {
      TaskStatus.waiting: counts['waiting'] as int? ?? 0,
      TaskStatus.inProgress: counts['in_progress'] as int? ?? 0,
      TaskStatus.review: counts['review'] as int? ?? 0,
      TaskStatus.done: counts['done'] as int? ?? 0,
    },
  );
}

Member _member(dynamic j) => Member(
  _user(j['user']),
  j['role'] as String,
  joinedAt: _time(j['joinedAt']),
  division: j['division'] as String?,
);

Comment _comment(dynamic j) => Comment(
  author: _user(j['author']),
  body: j['body'] as String,
  createdAt: _time(j['createdAt'])!,
);

Task _task(dynamic j) => Task(
  id: j['id'] as int,
  name: j['name'] as String,
  status: TaskStatus.values.byName(j['status'] as String),
  priority: Priority.fromLevel(j['priority'] as int),
  dueDate: _time(j['dueDate']),
  description: j['description'] as String?,
  assigneeId: j['assigneeId'] as int?,
  creatorId: j['creatorId'] as int?,
  proofRule: ProofKind.fromName(j['requiredProofType']),
  recurringTaskId: j['recurringTaskId'] as int?,
  personal: j['personal'] as bool,
  code: j['code'] as String?,
  parentId: j['parentId'] as int?,
  completedAt: _time(j['completedAt']),
  repeat: j['repeat'] == null ? null : repeatFromJson(j['repeat']),
  seriesId: j['seriesId'] as int?,
);

Occurrence _occurrence(dynamic j) => Occurrence(
  task: _task(j['task']),
  finishedAt: _time(j['finishedAt']),
  onTime: j['onTime'] as bool?,
  proofUrl: j['proofUrl'] as String?,
);

/// A rule as the server writes it, in a task or in a log row's `changes`.
/// `until` is a day, not an instant: `YYYY-MM-DD`.
Repeat repeatFromJson(dynamic j) => Repeat(
  every: j['every'] as int,
  unit: RepeatUnit.values.byName(j['unit'] as String),
  weekdays: [for (final d in j['weekdays']) d as int],
  until: j['until'] == null ? null : DateTime.parse(j['until'] as String),
  count: j['count'] as int?,
);

Map<String, Object?>? _repeatJson(Repeat? r) => r == null
    ? null
    : {
        'every': r.every,
        'unit': r.unit.name,
        'weekdays': r.weekdays,
        'until': r.until?.toIso8601String().substring(0, 10),
        'count': r.count,
      };

/// `{"error": "..."}` from a JSON error body; null for a text body.
String? _errorCode(String body) {
  if (!body.startsWith('{')) return null;
  try {
    return (jsonDecode(body) as Map<String, dynamic>)['error'] as String?;
  } on FormatException {
    return null;
  }
}

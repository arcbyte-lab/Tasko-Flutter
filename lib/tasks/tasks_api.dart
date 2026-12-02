import 'http_tasks_api.dart' show ApiException;
import 'models.dart';
import 'task_rules.dart';

/// What the app needs from the server. The only seam in the app:
/// [HttpTasksApi] talks to Tasko-API; the fake below runs the tests.
abstract interface class TasksApi {
  Future<User> me();

  /// `private`, then the user's divisions, then their projects.
  Future<List<TaskTab>> myTabs();

  /// Top-level tasks only. A division tab holds only tasks with no project
  /// (arcbyte decision 0002).
  Future<List<Task>> tasksFor(TaskTab tab);

  /// The server sets completed_date / review_date alongside. Moving to
  /// review needs [proofUrl] (arcbyte decision 0007).
  Future<Task> setStatus(Task task, TaskStatus status, {String? proofUrl});

  /// Who a task in [tab] can be assigned to, the current user first.
  Future<List<Member>> membersOf(TaskTab tab);

  /// Creates a task in [tab]: a personal task in `private`, otherwise a team
  /// task. The server fills in `code`, `division_id` and `creator_id`. A
  /// [repeat] needs a division lead and a due date (arcbyte decision 0012).
  Future<Task> createTask(
    TaskTab tab, {
    required String name,
    String? description,
    required Priority priority,
    DateTime? dueDate,
    int? assigneeId,
    Repeat? repeat,
  });

  /// Saves [task]'s editable fields: name, description, priority, due date
  /// and assignee.
  Future<Task> updateTask(Task task);

  Future<TaskDetail> detail(Task task);

  Future<Task> createSubtask(Task parent, String name);

  Future<Comment> addComment(Task task, String body);

  /// A `task_reviews` row: approve → done, reject → in progress.
  Future<Task> review(Task task, {required bool approve, String? reason});

  /// A `task_deadline_requests` row.
  Future<void> requestExtension(Task task, DateTime newDue, String reason);

  /// The creator archives the task; it leaves every tab (arcbyte decision 0019).
  Future<void> archiveTask(Task task);

  /// The Discussion list: tasks with comments, newest first; [query] is a
  /// task name or code.
  Future<DiscussionList> discussions({String query = ''});

  /// Opening a conversation reads it.
  Future<void> markDiscussionRead(Task task);

  /// The viewer's notifications, newest first.
  Future<List<AppNotification>> notifications();

  Future<void> markRead(String notificationId);

  Future<void> markAllRead();

  /// A project in division [divisionId]; the viewer becomes its owner. The
  /// returned tab carries `role: 'owner'` (arcbyte decision 0010).
  Future<TaskTab> createProject(
    int divisionId,
    String name, {
    String? description,
    DateTime? dueDate,
  });

  /// Up to 20 active users whose name or email contains [q], for the member
  /// picker.
  Future<List<User>> searchUsers(String q);

  /// Adds [userId] to [project] directly: there is no invitation step.
  Future<Member> addMember(
    TaskTab project,
    int userId, {
    String role = 'member',
  });

  Future<Member> setMemberRole(TaskTab project, int userId, String role);

  /// Removes [userId]; the viewer's own id leaves the project. Their open
  /// tasks there lose their assignee.
  Future<void> removeMember(TaskTab project, int userId);

  /// [division]'s live repeating tasks, soonest due first. Leads only
  /// (arcbyte decision 0012).
  Future<List<RepeatingSeries>> repeatingFor(TaskTab division);

  /// Every occurrence of a series, newest first.
  Future<List<Occurrence>> seriesHistory(int seriesId);

  /// Deletes the series' open task, and its rule with it, only while it is
  /// waiting; a started one fails with 409 and can only be stopped.
  Future<void> deleteSeries(int seriesId);

  /// 50 rows of [scope]'s log, newest first, older than [before]; [next] is
  /// the [before] for the next page, or null at the end.
  Future<({List<ActivityEntry> items, int? next})> activity(
    ActivityScope scope, {
    int? before,
  });

  /// One team task, for opening it from a log row. 404 once deleted, 403
  /// outside the viewer's tabs.
  Future<Task> task(int id);

  /// Media (A5): every visible project and division folder, with 0 files too.
  Future<({List<MediaFolder> projects, List<MediaFolder> divisions})>
  mediaFolders();

  /// The task folders in one folder, newest file first.
  Future<List<TaskFolder>> taskFolders(MediaFolder folder);

  /// A task's attachments and proofs, newest first.
  Future<List<MediaFile>> mediaFiles(int taskId);
}

/// In-memory [TasksApi] seeded with the mockups' sample data, dated relative
/// to [today] so "today" and "overdue" always look right.
///
/// The viewer is Mira: owner of tasko-web (so she reviews there), a plain
/// member of tasko-app (so she can ask for extensions there), and a
/// supervisor of tech (so she can create projects and set up repeats). Membership rules match
/// Tasko-API's, refused with the same [ApiException] statuses.
class FakeTasksApi implements TasksApi {
  FakeTasksApi({required DateTime today})
    : _today = DateTime(today.year, today.month, today.day) {
    _seed();
  }

  final DateTime _today;
  final _tasks = <TaskTab, List<Task>>{};
  final _comments = <int, List<Comment>>{};
  final _creatorOf = <int, int>{};
  final _notifications = <AppNotification>[];

  /// Newest first.
  final _proofs = <int, List<Proof>>{};

  /// A fixed log covering every action, oldest first. The fake's own changes
  /// don't add to it.
  final _activity = <ActivityEntry>[];

  /// An ended repeat's last rule, by its latest task's id (decision 0013).
  final _ended = <int, Repeat>{};
  final _tabs = [TaskTab.private, tech, taskoApp, taskoWeb];
  final _members = <TaskTab, List<Member>>{};

  /// What was sent, for tests to check.
  final reviews = <(int taskId, bool approve, String? reason)>[];
  final extensionRequests = <(int taskId, DateTime newDue, String reason)>[];
  final archived = <int>[];
  final _discussionRead = <int, DateTime>{};

  static const tech = TaskTab(TabKind.division, 1, 'tech');
  static const taskoApp = TaskTab(TabKind.project, 1, 'tasko-app');
  static const taskoWeb = TaskTab(TabKind.project, 2, 'tasko-web');

  static const _me = User(id: 1, name: 'Mira', email: 'mira@arcbyte.dev');
  static const _ana = User(id: 2, name: 'Ana');
  static const _budi = User(id: 3, name: 'Budi');

  /// Everyone who can log in. Gita is in no project, to be added in tests.
  static const users = [
    _me,
    _ana,
    _budi,
    User(id: 4, name: 'Citra', email: 'citra@arcbyte.dev'),
    User(id: 5, name: 'Dimas', email: 'dimas@arcbyte.dev'),
    User(id: 6, name: 'Eka', email: 'eka@arcbyte.dev'),
    User(id: 7, name: 'Fajar', email: 'fajar@arcbyte.dev'),
    User(id: 8, name: 'Gita', email: 'gita@arcbyte.dev'),
  ];

  @override
  Future<User> me() async => _me;

  @override
  Future<List<TaskTab>> myTabs() async => [for (final t in _tabs) _mine(t)];

  @override
  Future<List<Task>> tasksFor(TaskTab tab) async => [
    for (final t in _tasks[tab] ?? <Task>[])
      if (t.parentId == null) t,
  ];

  @override
  Future<Task> setStatus(
    Task task,
    TaskStatus status, {
    String? proofUrl,
  }) async {
    if (proofUrl != null) {
      (_proofs[task.id] ??= []).insert(
        0,
        Proof(url: proofUrl, author: _me, createdAt: DateTime.now()),
      );
    }
    final done = _replace(
      task.copyWith(
        status: status,
        completedAt: () => status == TaskStatus.done ? DateTime.now() : null,
      ),
    );
    if (status == TaskStatus.done) _nextOccurrence(done);
    return _find(done.id, personal: done.personal);
  }

  /// As Tasko-API does (arcbyte decisions 0009, 0012): finishing a repeating
  /// task creates the next one, one step later, and the rule moves onto it.
  void _nextOccurrence(Task done) {
    final r = done.repeat, due = done.dueDate;
    if (r == null || due == null) return;
    if (r.count == 1) return _end(done);
    // ponytail: steps whole units and ignores weekdays; the server's nextDue is the real one.
    final next = switch (r.unit) {
      RepeatUnit.day => due.add(Duration(days: r.every)),
      RepeatUnit.week => due.add(Duration(days: 7 * r.every)),
      RepeatUnit.month => DateTime(
        due.year,
        due.month + r.every,
        due.day,
        due.hour,
        due.minute,
      ),
      RepeatUnit.year => DateTime(
        due.year + r.every,
        due.month,
        due.day,
        due.hour,
        due.minute,
      ),
    };
    final until = r.until;
    if (until != null && next.isAfter(until.add(const Duration(days: 1)))) {
      return _end(done);
    }
    _replace(done.copyWith(repeat: () => null));
    _add(
      _tabOf(done),
      Task(
        id: _nextId(),
        name: done.name,
        description: done.description,
        priority: done.priority,
        dueDate: next,
        assigneeId: done.assigneeId,
        requiredProofType: done.requiredProofType,
        status: TaskStatus.waiting,
        repeat: Repeat(
          every: r.every,
          unit: r.unit,
          weekdays: r.weekdays,
          until: r.until,
          count: r.count == null ? null : r.count! - 1,
        ),
        seriesId: done.seriesId,
      ),
      creator: _me,
    );
  }

  /// The repeat ran out: it ends, and stays listed until deleted.
  void _end(Task last) {
    _ended[last.id] = last.repeat!;
    _replace(last.copyWith(repeat: () => null));
  }

  @override
  Future<List<Member>> membersOf(TaskTab tab) async {
    if (tab.kind != TabKind.private && _memberIn(tab, _me.id) == null) {
      _refuse(403, 'Not a member');
    }
    return [...?_members[tab]];
  }

  @override
  Future<Task> createTask(
    TaskTab tab, {
    required String name,
    String? description,
    required Priority priority,
    DateTime? dueDate,
    int? assigneeId,
    Repeat? repeat,
  }) async {
    final personal = tab.kind == TabKind.private;
    if (repeat != null && !canManageRepeats(_mine(tab))) {
      _refuse(403, 'Only a division admin or supervisor can set up a repeat');
    }
    final id = _nextId();
    return _add(
      tab,
      Task(
        id: id,
        name: name,
        description: description,
        priority: priority,
        dueDate: dueDate,
        assigneeId: personal ? null : assigneeId,
        status: personal ? TaskStatus.todo : TaskStatus.waiting,
        personal: personal,
        repeat: repeat,
        seriesId: repeat == null ? null : id,
      ),
      creator: _me,
    );
  }

  @override
  Future<Task> updateTask(Task task) async {
    final before = _find(task.id, personal: task.personal);
    if (!_sameRule(before.repeat, task.repeat) &&
        !canManageRepeats(_mine(_tabOf(task)))) {
      _refuse(403, 'Only a division admin or supervisor can set up a repeat');
    }
    // Stopping ends the repeat; turning it on starts a series, or continues
    // the one it was in.
    if (task.repeat == null) {
      if (before.repeat != null) _ended[task.id] = before.repeat!;
      return _replace(task);
    }
    _ended.remove(task.id);
    return _replace(task.copyWith(seriesId: () => before.seriesId ?? task.id));
  }

  static bool _sameRule(Repeat? a, Repeat? b) =>
      a == b ||
      (a != null &&
          b != null &&
          a.every == b.every &&
          a.unit == b.unit &&
          a.until == b.until &&
          a.count == b.count &&
          a.weekdays.join() == b.weekdays.join());

  @override
  Future<TaskDetail> detail(Task task) async {
    final tab = _tabOf(task);
    final assignee = (await membersOf(
      tab,
    )).map((m) => m.user).where((u) => u.id == task.assigneeId).firstOrNull;
    final team = !task.personal;
    return TaskDetail(
      tab: tab,
      subtasks: [
        for (final t in _tasks[tab]!)
          if (t.parentId == task.id) t,
      ],
      comments: [...?_comments[task.id]],
      assignee: assignee,
      proof: team ? _proofs[task.id]?.first : null,
      proofs: team ? [...?_proofs[task.id]] : const [],
      pendingExtension: team
          ? extensionRequests.where((r) => r.$1 == task.id).lastOrNull?.$2
          : null,
      canReview: team && tab == taskoWeb,
      canArchive: team && _creatorOf[task.id] == _me.id,
      canRequestExtension: team && tab != taskoWeb && task.assigneeId == _me.id,
      canRepeat:
          tab.kind == TabKind.division &&
          task.parentId == null &&
          canManageRepeats(_mine(tab)),
      canViewLog: team && _opensLog(tab),
    );
  }

  @override
  Future<({List<MediaFolder> projects, List<MediaFolder> divisions})>
  mediaFolders() async => (
    projects: [
      MediaFolder(
        kind: TabKind.project,
        id: taskoWeb.id,
        name: 'Tasko Web',
        division: 'tech',
        files: 4,
        lastUpdated: _today.subtract(const Duration(days: 1)),
      ),
      MediaFolder(
        kind: TabKind.project,
        id: taskoApp.id,
        name: 'Tasko App',
        division: 'tech',
        files: 0,
      ),
    ],
    divisions: [
      MediaFolder(kind: TabKind.division, id: tech.id, name: 'tech', files: 0),
    ],
  );

  /// The task whose folder holds the fixture files.
  Task get _mediaTask =>
      _tasks[taskoWeb]!.firstWhere((t) => t.name == 'Fix login redirect');

  @override
  Future<List<TaskFolder>> taskFolders(MediaFolder folder) async => [
    if (folder.files > 0) ...[
      TaskFolder(
        taskId: _mediaTask.id,
        code: _mediaTask.code,
        name: _mediaTask.name,
        files: 4,
        lastUpdated: _today.subtract(const Duration(days: 1)),
      ),
      TaskFolder(taskId: 902, code: 'TW-0027', name: 'Product tour', files: 0),
    ],
  ];

  @override
  Future<List<MediaFile>> mediaFiles(int taskId) async => [
    if (taskId == _mediaTask.id) ...[
      MediaFile(
        id: 'attachment-1',
        name: 'notif-types-mobile.png',
        type: MediaType.image,
        size: 145408,
        mime: 'image/png',
        width: 1080,
        height: 720,
        url: 'https://example.invalid/notif-types-mobile.png',
        uploadedAt: _today.subtract(const Duration(days: 1)),
        uploader: _ana,
      ),
      MediaFile(
        id: 'attachment-2',
        name: 'Spec notification types.pdf',
        type: MediaType.document,
        size: 215040,
        mime: 'application/pdf',
        url: 'https://example.invalid/spec.pdf',
        uploadedAt: _today.subtract(const Duration(days: 3)),
        uploader: _me,
      ),
      MediaFile(
        id: 'attachment-3',
        name: 'notif-types-web.png',
        type: MediaType.image,
        size: 8499,
        mime: 'image/png',
        url: 'https://example.invalid/notif-types-web.png',
        uploadedAt: _today.subtract(const Duration(days: 4)),
        uploader: _budi,
      ),
      MediaFile(
        id: 'proof-1',
        name: 'figma.com',
        type: MediaType.link,
        url: 'https://figma.com/file/notif',
        uploadedAt: _today.subtract(const Duration(days: 5)),
        uploader: _budi,
      ),
    ],
  ];

  @override
  Future<Task> task(int id) async {
    final t = _tasks.values
        .expand((l) => l)
        .where((t) => t.id == id && !t.personal)
        .firstOrNull;
    if (t == null) _refuse(404, 'No such task');
    if (_memberIn(_tabOf(t), _me.id) == null) _refuse(403, 'Not a member');
    return t;
  }

  bool _opensLog(TaskTab tab) => tab.kind == TabKind.project
      ? canViewProjectLog(_mine(tab))
      : canViewDivisionLog(_mine(tab));

  /// The server's filters and access rules (arcbyte decision 0014). Every
  /// project is in [tech], the only division.
  @override
  Future<({List<ActivityEntry> items, int? next})> activity(
    ActivityScope scope, {
    int? before,
  }) async {
    bool tabRow(ActivityEntry e) =>
        e.action.startsWith('project.') || e.action.startsWith('member.');
    Never leadsOnly() => _refuse(403, 'Only a lead can open this log');
    final bool Function(ActivityEntry) shows;
    switch (scope) {
      case TaskLog(:final task):
        if (!_opensLog(_tabOf(task))) leadsOnly();
        shows = (e) => e.subject.type == 'task' && e.subject.id == task.id;
      case TabLog(:final tab):
        if (_memberIn(tab, _me.id) == null) _refuse(403, 'Not a member');
        if (!_opensLog(tab)) leadsOnly();
        shows = tab.kind == TabKind.project
            ? (e) => e.tab == tab
            : (e) =>
                  e.tab == tab || (e.tab.kind == TabKind.project && tabRow(e));
      case UserLog(:final user):
        final self = user.id == _me.id;
        if (!self && !(_opensLog(tech) && _memberIn(tech, user.id) != null)) {
          _refuse(
            403,
            'Only they or a lead of their division can open this log',
          );
        }
        shows = (e) =>
            (e.actor?.id == user.id || e.target?.id == user.id) &&
            (self ||
                _opensLog(e.tab) ||
                (e.tab.kind == TabKind.project &&
                    tabRow(e) &&
                    _opensLog(tech)));
    }
    final rows = [
      for (final e in _activity.reversed)
        if (shows(e) && (before == null || e.id < before)) e,
    ];
    final items = rows.take(50).toList();
    return (items: items, next: rows.length > 50 ? items.last.id : null);
  }

  @override
  Future<Task> createSubtask(Task parent, String name) async => _add(
    _tabOf(parent),
    Task(
      id: _nextId(),
      name: name,
      parentId: parent.id,
      personal: parent.personal,
      status: parent.personal ? TaskStatus.todo : TaskStatus.waiting,
      assigneeId: parent.assigneeId,
    ),
    creator: _me,
  );

  @override
  Future<Comment> addComment(Task task, String body) async {
    final c = Comment(author: _me, body: body, createdAt: DateTime.now());
    (_comments[task.id] ??= []).add(c);
    return c;
  }

  @override
  Future<Task> review(
    Task task, {
    required bool approve,
    String? reason,
  }) async {
    reviews.add((task.id, approve, reason));
    return setStatus(task, approve ? TaskStatus.done : TaskStatus.inProgress);
  }

  @override
  Future<void> requestExtension(
    Task task,
    DateTime newDue,
    String reason,
  ) async => extensionRequests.add((task.id, newDue, reason));

  @override
  Future<DiscussionList> discussions({String query = ''}) async {
    final q = query.trim().toLowerCase();
    final all = <Task>[for (final list in _tasks.values) ...list];
    final rows = <Discussion>[];
    for (final task in all) {
      final thread = _comments[task.id];
      if (thread == null || thread.isEmpty || task.personal) continue;
      if (_memberIn(_tabOf(task), _me.id) == null) continue;
      if (q.isNotEmpty &&
          !task.name.toLowerCase().contains(q) &&
          !(task.code ?? '').toLowerCase().contains(q)) {
        continue;
      }
      final read = _discussionRead[task.id];
      final last = thread.last;
      rows.add(
        Discussion(
          taskId: task.id,
          code: task.code,
          name: task.name,
          tabName: _tabOf(task).name,
          lastAuthor: last.author,
          lastBody: last.body,
          lastAt: last.createdAt,
          unread: thread
              .where(
                (c) =>
                    c.author.id != _me.id &&
                    (read == null || c.createdAt.isAfter(read)),
              )
              .length,
        ),
      );
    }
    rows.sort((a, b) => b.lastAt.compareTo(a.lastAt));
    return DiscussionList(rows, rows.where((d) => d.unread > 0).length);
  }

  @override
  Future<void> markDiscussionRead(Task task) async =>
      _discussionRead[task.id] = DateTime.now();

  @override
  Future<void> archiveTask(Task task) async {
    archived.add(task.id);
    for (final list in _tasks.values) {
      list.removeWhere((t) => t.id == task.id || t.parentId == task.id);
    }
  }

  @override
  Future<List<AppNotification>> notifications() async =>
      [..._notifications]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<void> markRead(String notificationId) async {
    final i = _notifications.indexWhere((n) => n.id == notificationId);
    if (i != -1) _notifications[i] = _notifications[i].markRead(DateTime.now());
  }

  @override
  Future<void> markAllRead() async {
    final now = DateTime.now();
    _notifications.setAll(0, _notifications.map((n) => n.markRead(now)));
  }

  @override
  Future<TaskTab> createProject(
    int divisionId,
    String name, {
    String? description,
    DateTime? dueDate,
  }) async {
    final division = _tabs.firstWhere(
      (t) => t.kind == TabKind.division && t.id == divisionId,
      orElse: () => _refuse(403, 'Not a member'),
    );
    if (!canCreateProject(_mine(division))) {
      _refuse(403, 'Only a division admin or supervisor can create a project');
    }
    final id = _tabs.where((t) => t.kind == TabKind.project).length + 1;
    final tab = TaskTab(TabKind.project, id, name.trim());
    _tabs.add(tab);
    _tasks[tab] = [];
    _members[tab] = [const Member(_me, 'owner')];
    return _mine(tab);
  }

  @override
  Future<List<User>> searchUsers(String q) async {
    final needle = q.trim().toLowerCase();
    return [
      for (final u in users)
        if (u.name.toLowerCase().contains(needle) ||
            (u.email ?? '').toLowerCase().contains(needle))
          u,
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<Member> addMember(
    TaskTab project,
    int userId, {
    String role = 'member',
  }) async {
    final mine = _mine(project);
    if (!canManageMembers(mine)) {
      _refuse(403, 'Only an owner or person-in-charge can add members');
    }
    if (role == 'owner' && mine.role != 'owner') _ownersOnly();
    final user = users.where((u) => u.id == userId).firstOrNull;
    if (user == null) _refuse(404, 'No such user');
    if (_memberIn(project, userId) != null) _refuse(409, 'Already a member');
    final m = Member(user, role);
    _members[project]!.add(m);
    return m;
  }

  @override
  Future<Member> setMemberRole(TaskTab project, int userId, String role) async {
    final mine = _mine(project);
    if (!canManageMembers(mine)) {
      _refuse(403, 'Only an owner or person-in-charge can change roles');
    }
    final current = _memberIn(project, userId) ?? _notMember();
    if ((role == 'owner' || current.role == 'owner') && mine.role != 'owner') {
      _ownersOnly();
    }
    if (current.role == 'owner' && role != 'owner') _keepAnOwner(project);
    final list = _members[project]!;
    return list[list.indexOf(current)] = Member(current.user, role);
  }

  @override
  Future<void> removeMember(TaskTab project, int userId) async {
    final mine = _mine(project);
    final self = userId == _me.id;
    if (!self && !canManageMembers(mine)) {
      _refuse(403, 'Only an owner or person-in-charge can remove members');
    }
    final current = _memberIn(project, userId) ?? _notMember();
    if (!self && current.role == 'owner' && mine.role != 'owner') _ownersOnly();
    if (current.role == 'owner') _keepAnOwner(project);
    _members[project]!.remove(current);
    // Open but not in review: review keeps its assignee (arcbyte decision 0010).
    final tasks = _tasks[project]!;
    for (final (i, t) in tasks.indexed) {
      if (t.assigneeId == userId &&
          t.status != TaskStatus.review &&
          isOpen(t)) {
        tasks[i] = t.copyWith(assigneeId: () => null);
      }
    }
    if (self) _tabs.remove(project);
  }

  @override
  Future<List<RepeatingSeries>> repeatingFor(TaskTab division) async {
    _assertLead(division);
    final all = _tasks[division] ?? <Task>[];
    // Live soonest first, then ended latest first, as the server sorts them.
    final live = [
      for (final t in all)
        if (t.repeat != null && t.parentId == null) t,
    ]..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final ended = [
      for (final t in all)
        if (_ended.containsKey(t.id)) t,
    ]..sort((a, b) => b.dueDate!.compareTo(a.dueDate!));
    return [
      for (final t in [...live, ...ended])
        RepeatingSeries(
          t,
          [
            for (final o in _occurrences(
              t.seriesId!,
            ).where((o) => o.onTime != null).take(5))
              o.onTime!,
          ],
          rule: t.repeat ?? _ended[t.id]!,
          ended: t.repeat == null,
        ),
    ];
  }

  @override
  Future<List<Occurrence>> seriesHistory(int seriesId) async {
    final list = _occurrences(seriesId);
    if (list.isEmpty) _refuse(404, 'No such series');
    _assertLead(_tabOf(list.first.task));
    return list;
  }

  @override
  Future<void> deleteSeries(int seriesId) async {
    final head = _tasks.values
        .expand((l) => l)
        .where(
          (t) =>
              t.seriesId == seriesId &&
              (t.repeat != null || _ended.containsKey(t.id)),
        )
        .firstOrNull;
    if (head == null) _refuse(404, 'No such repeating task');
    final tab = _tabOf(head);
    _assertLead(tab);
    if (head.repeat != null) {
      if (head.status != TaskStatus.waiting) {
        _refuse(409, 'Already started — stop repeating instead');
      }
      _tasks[tab]!.remove(head);
    }
    // The series leaves the view; its finished tasks stay (decision 0013).
    _ended.remove(head.id);
    final list = _tasks[tab]!;
    for (final (i, t) in list.indexed) {
      if (t.seriesId == seriesId) list[i] = t.copyWith(seriesId: () => null);
    }
  }

  /// A series, newest due first. Finished when it was ticked done: the fake
  /// keeps no review date.
  List<Occurrence> _occurrences(int seriesId) {
    final list = [
      for (final t in _tasks.values.expand((l) => l))
        if (t.seriesId == seriesId) t,
    ]..sort((a, b) => b.dueDate!.compareTo(a.dueDate!));
    return [
      for (final t in list)
        Occurrence(
          task: t,
          finishedAt: t.status == TaskStatus.done ? t.completedAt : null,
          onTime: t.status == TaskStatus.done
              ? !t.completedAt!.isAfter(t.dueDate!)
              : null,
          proofUrl: _proofs[t.id]?.first.url,
        ),
    ];
  }

  void _assertLead(TaskTab division) {
    if (!canManageRepeats(_mine(division))) {
      _refuse(403, 'Only a division admin or supervisor can see repeats');
    }
  }

  Task _find(int id, {bool personal = false}) => _tasks.values
      .expand((l) => l)
      .firstWhere((t) => t.id == id && t.personal == personal);

  /// [tab] with the viewer's role in it.
  // The fake's one division is tech, so every project sits in it.
  TaskTab _mine(TaskTab tab) => TaskTab(
    tab.kind,
    tab.id,
    tab.name,
    role: _memberIn(tab, _me.id)?.role,
    divisionId: tab.kind == TabKind.project ? tech.id : null,
  );

  Member? _memberIn(TaskTab tab, int userId) =>
      _members[tab]?.where((m) => m.user.id == userId).firstOrNull;

  void _keepAnOwner(TaskTab project) {
    if (_members[project]!.where((m) => m.role == 'owner').length < 2) {
      _refuse(422, 'A project needs an owner');
    }
  }

  static Never _refuse(int status, String message) =>
      throw ApiException(status, message);
  static Never _ownersOnly() =>
      _refuse(403, 'Only an owner can make or remove an owner');
  static Never _notMember() => _refuse(404, 'Not a member of this project');

  void _seedActivity(DateTime now) {
    Task named(String name) =>
        _tasks.values.expand((l) => l).firstWhere((t) => t.name == name);
    final deploy = named('Deploy staging');
    final pr = named('Review PR #42');
    final footer = named('Fix footer links');
    final ci = named('Set up CI');
    const dimas = User(id: 5, name: 'Dimas');
    const fajar = User(id: 7, name: 'Fajar');
    const gita = User(id: 8, name: 'Gita');
    String day(int offset) =>
        _today.add(Duration(days: offset)).toUtc().toIso8601String();
    const weekly = {
      'every': 1,
      'unit': 'week',
      'weekdays': [1],
      'until': null,
      'count': null,
    };
    final monThu = {
      ...weekly,
      'weekdays': [1, 4],
    };
    // A repeat in tech, which has no seeded tasks; its rows point at ids
    // that aren't in the fake.
    const backups = (type: 'task', id: 900, label: 'Rotate backups');
    const nextBackups = (type: 'task', id: 901, label: 'Rotate backups');

    var hoursAgo = 24 * 30;
    void log(
      String action,
      User actor,
      TaskTab tab,
      ({String type, int id, String label}) subject, {
      User? target,
      Map<String, dynamic> changes = const {},
    }) {
      _activity.add(
        ActivityEntry(
          id: _activity.length + 1,
          action: action,
          actor: actor,
          actorName: actor.name,
          subject: subject,
          target: target,
          tab: tab,
          changes: changes,
          createdAt: now.subtract(Duration(hours: hoursAgo)),
        ),
      );
      hoursAgo -= 20;
    }

    ({String type, int id, String label}) task(Task t) =>
        (type: 'task', id: t.id, label: t.name);
    ({String type, int id, String label}) member(User u) =>
        (type: 'member', id: u.id, label: u.name);

    log(
      'project.created',
      _me,
      taskoWeb,
      (type: 'project', id: taskoWeb.id, label: 'tasko-web'),
      changes: {'dueDate': null},
    );
    log(
      'member.added',
      _me,
      taskoWeb,
      member(_budi),
      target: _budi,
      changes: {'role': 'member'},
    );
    log(
      'member.added',
      _me,
      taskoWeb,
      member(gita),
      target: gita,
      changes: {'role': 'member'},
    );
    log(
      'member.role_changed',
      _me,
      taskoWeb,
      member(_ana),
      target: _ana,
      changes: {
        'role': ['member', 'person-in-charge'],
      },
    );
    log(
      'member.removed',
      _me,
      taskoWeb,
      member(gita),
      target: gita,
      changes: {'role': 'member', 'unassignedTaskIds': []},
    );
    log(
      'member.left',
      fajar,
      taskoApp,
      member(fajar),
      changes: {
        'role': 'member',
        'unassignedTaskIds': [ci.id],
      },
    );
    log(
      'task.created',
      _ana,
      taskoWeb,
      task(deploy),
      target: _me,
      changes: {'name': 'Deploy to staging', 'priority': 2},
    );
    log(
      'task.renamed',
      _ana,
      taskoWeb,
      task(deploy),
      changes: {
        'name': ['Deploy to staging', 'Deploy staging'],
      },
    );
    log(
      'task.description_changed',
      _ana,
      taskoWeb,
      task(deploy),
      changes: {
        'description': [null, 'Use the preview channel'],
      },
    );
    log(
      'task.priority_changed',
      _ana,
      taskoWeb,
      task(deploy),
      changes: {
        'priority': [2, 3],
      },
    );
    log(
      'task.due_changed',
      _ana,
      taskoWeb,
      task(deploy),
      changes: {
        'dueDate': [day(3), day(1)],
      },
    );
    log(
      'subtask.added',
      _me,
      taskoWeb,
      task(deploy),
      changes: {'subtask': 'Run smoke tests'},
    );
    log(
      'comment.added',
      _budi,
      taskoWeb,
      task(deploy),
      target: _me,
      changes: {'body': 'Staging keys are in the vault'},
    );
    log(
      'task.unassigned',
      _me,
      taskoWeb,
      task(pr),
      target: dimas,
      changes: {
        'assigneeId': [5, 3],
        'assigneeName': 'Dimas',
      },
    );
    log(
      'task.assigned',
      _me,
      taskoWeb,
      task(pr),
      target: _budi,
      changes: {
        'assigneeId': [5, 3],
        'assigneeName': 'Budi',
      },
    );
    log(
      'task.started',
      _budi,
      taskoWeb,
      task(pr),
      changes: {
        'status': ['waiting', 'in_progress'],
      },
    );
    log(
      'task.sent_to_review',
      _budi,
      taskoWeb,
      task(pr),
      changes: {
        'status': ['in_progress', 'review'],
        'proofUrl': 'https://drive.example/pr42.png',
      },
    );
    log(
      'task.rejected',
      _me,
      taskoWeb,
      task(pr),
      target: _budi,
      changes: {
        'status': ['review', 'in_progress'],
        'reason': 'Screenshot is blurry',
      },
    );
    log(
      'task.sent_to_review',
      _budi,
      taskoWeb,
      task(pr),
      changes: {
        'status': ['in_progress', 'review'],
        'proofUrl': 'https://drive.example/pr42-2.png',
      },
    );
    log(
      'task.completed',
      _me,
      taskoWeb,
      task(footer),
      changes: {
        'status': ['in_progress', 'done'],
      },
    );
    log(
      'task.reopened',
      _me,
      taskoWeb,
      task(footer),
      changes: {
        'status': ['done', 'waiting'],
      },
    );
    log(
      'task.approved',
      _ana,
      taskoWeb,
      task(footer),
      target: _me,
      changes: {
        'status': ['review', 'done'],
      },
    );
    log(
      'deadline.requested',
      _me,
      taskoApp,
      task(ci),
      changes: {
        'dueDate': [day(1), day(4)],
        'reason': 'Runner quota',
      },
    );
    log(
      'repeat.set',
      _me,
      tech,
      backups,
      changes: {
        'repeat': [null, weekly],
      },
    );
    log(
      'repeat.changed',
      _me,
      tech,
      backups,
      changes: {
        'repeat': [weekly, monThu],
      },
    );
    log(
      'repeat.next_created',
      _me,
      tech,
      nextBackups,
      target: _budi,
      changes: {'fromTaskId': 900, 'dueDate': day(4)},
    );
    log(
      'repeat.stopped',
      _me,
      tech,
      nextBackups,
      changes: {
        'repeat': [monThu, null],
      },
    );
    log('series.deleted', _me, tech, (
      type: 'series',
      id: 900,
      label: 'Rotate backups',
    ));
  }

  TaskTab _tabOf(Task task) => _tasks.entries
      .firstWhere(
        (e) =>
            e.value.any((t) => t.id == task.id && t.personal == task.personal),
      )
      .key;

  int _nextId() =>
      _tasks.values
          .expand((l) => l)
          .fold(0, (max, t) => t.id > max ? t.id : max) +
      1;

  Task _add(TaskTab tab, Task task, {required User creator}) {
    final made = task.copyWith(creatorId: creator.id);
    (_tasks[tab] ??= []).add(made);
    _creatorOf[task.id] = creator.id;
    return made;
  }

  Task _replace(Task updated) {
    for (final list in _tasks.values) {
      final i = list.indexWhere(
        (t) => t.id == updated.id && t.personal == updated.personal,
      );
      if (i != -1) list[i] = updated;
    }
    return updated;
  }

  void _seed() {
    DateTime day(int offset, [int hour = 0]) =>
        _today.add(Duration(days: offset, hours: hour));
    var webCode = 40, appCode = 10;
    Task t(
      TaskTab tab,
      String name,
      Priority priority,
      TaskStatus status,
      int? due, {
      String? proof,
      String? note,
      int hour = 0,
      int assignee = 1,
    }) => _add(
      tab,
      Task(
        id: _nextId(),
        name: name,
        priority: priority,
        status: status,
        dueDate: due == null ? null : day(due, hour),
        requiredProofType: proof,
        description: note,
        assigneeId: assignee,
        code: tab == taskoWeb
            ? 'TW-${(++webCode).toString().padLeft(4, '0')}'
            : 'TA-${(++appCode).toString().padLeft(4, '0')}',
        completedAt: status == TaskStatus.done ? day(due ?? 0) : null,
      ),
      creator: _ana,
    );
    Task p(String name, Priority priority, TaskStatus status, int? due) => _add(
      TaskTab.private,
      Task(
        id: _nextId(),
        name: name,
        priority: priority,
        status: status,
        dueDate: due == null ? null : day(due),
        personal: true,
        completedAt: status == TaskStatus.done ? day(due ?? 0) : null,
      ),
      creator: _me,
    );
    Task sub(Task parent, String name, {bool done = false}) => _add(
      _tabOf(parent),
      Task(
        id: _nextId(),
        name: name,
        parentId: parent.id,
        personal: parent.personal,
        assigneeId: parent.assigneeId,
        status: done
            ? TaskStatus.done
            : (parent.personal ? TaskStatus.todo : TaskStatus.waiting),
      ),
      creator: _me,
    );

    final (low, medium, high, urgent) = (
      Priority.low,
      Priority.medium,
      Priority.high,
      Priority.urgent,
    );
    final (waiting, inProgress, review, done, todo) = (
      TaskStatus.waiting,
      TaskStatus.inProgress,
      TaskStatus.review,
      TaskStatus.done,
      TaskStatus.todo,
    );

    _tasks[TaskTab.private] = [];
    _tasks[tech] = [];
    List<Member> members(String mira, String ana) => [
      Member(_me, mira),
      Member(_ana, ana),
      for (final u in users.sublist(2, 7)) Member(u, 'member'),
    ];
    _members[tech] = members('supervisor', 'admin');
    _members[taskoApp] = members('member', 'person-in-charge');
    _members[taskoWeb] = members('owner', 'person-in-charge');
    final domain = p('Buy domain', medium, todo, 3);
    p('Renew passport', high, todo, 2);
    p('Book dentist', medium, inProgress, 0);
    p('Pay internet bill', urgent, todo, -2);
    p('Read Flutter release notes', low, todo, null);
    p('Buy groceries', medium, done, -1);
    sub(domain, 'Compare registrars', done: true);
    sub(domain, 'Set up DNS');

    t(taskoApp, 'Set up CI', high, inProgress, 1);
    t(taskoApp, 'Port theme tokens', medium, waiting, 3);
    t(taskoApp, 'Draft API contract', medium, waiting, 3);
    t(taskoApp, 'Pick an icon set', low, done, -3);

    final login = t(
      taskoWeb,
      'Fix login redirect',
      urgent,
      inProgress,
      -4,
      hour: 17,
      proof: 'image',
      note:
          'After login, users land on /home instead of the page they came '
          'from. Keep the return URL and redirect back.',
    );
    t(taskoWeb, 'Write onboarding copy', medium, waiting, 0);
    t(taskoWeb, 'Review PR #42', high, review, 0, proof: 'image', assignee: 3);
    t(taskoWeb, 'Deploy staging', high, waiting, 1);
    t(
      taskoWeb,
      'Upload release screenshots',
      medium,
      waiting,
      2,
      proof: 'image',
    );
    t(taskoWeb, 'Design empty state', low, waiting, 7);
    t(taskoWeb, 'Fix navbar on mobile', high, inProgress, 7);
    t(taskoWeb, 'QA checkout flow', medium, review, 7, proof: 'file');
    t(taskoWeb, 'Write release notes', medium, waiting, 7);
    t(taskoWeb, 'Add 404 page', low, waiting, 7);
    t(taskoWeb, 'Update favicon', low, inProgress, 13);
    t(taskoWeb, 'Clean up old branches', low, waiting, null);
    t(taskoWeb, 'Set up analytics', medium, done, -2);
    t(taskoWeb, 'Fix footer links', low, done, -5);
    t(taskoWeb, 'Compress hero images', low, done, -6);
    sub(login, 'Reproduce on Safari', done: true);
    sub(login, 'Store return URL');
    sub(login, 'Add redirect test');

    final now = DateTime.now();
    var n = 0;
    void note(String text, Duration ago, {User? actor, bool read = false}) =>
        _notifications.add(
          AppNotification(
            id: 'n${++n}',
            text: text,
            actor: actor,
            createdAt: now.subtract(ago),
            readAt: read ? now : null,
          ),
        );
    note(
      'Ana assigned you Deploy staging',
      const Duration(minutes: 5),
      actor: _ana,
    );
    note(
      'Your extension request for Fix login redirect was approved',
      const Duration(hours: 1),
    );
    note('Write onboarding copy is due today', const Duration(hours: 2));
    note(
      'Budi commented on Review PR #42',
      const Duration(days: 1),
      actor: _budi,
      read: true,
    );
    note(
      'Citra moved Design empty state to in progress',
      const Duration(days: 1, hours: 2),
      actor: const User(id: 4, name: 'Citra'),
      read: true,
    );
    note(
      'Dimas mentioned you in Update favicon',
      const Duration(days: 2),
      actor: const User(id: 5, name: 'Dimas'),
      read: true,
    );
    note(
      'Budi marked Pick an icon set as done',
      const Duration(days: 2, hours: 3),
      actor: _budi,
      read: true,
    );

    _seedActivity(now);

    _comments[login.id] = [
      Comment(
        author: _ana,
        body: 'Only happens on Safari for me. Chrome is fine.',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      Comment(
        author: _budi,
        body: "Can this ship before Friday's release?",
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
    ];
  }
}

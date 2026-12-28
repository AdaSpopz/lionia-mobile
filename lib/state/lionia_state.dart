import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lionia_mobile/config/app_config.dart';
import 'package:lionia_mobile/l10n/app_strings.dart';
import 'package:lionia_mobile/models/models.dart';
import 'package:lionia_mobile/security/e2e_cipher.dart';
import 'package:lionia_mobile/services/notification_service.dart';
import 'package:lionia_mobile/services/supabase_sync_service.dart';

enum ScheduleTaskStatus { completed, expired, missed, pending }

class ScheduleEntry {
  final TaskItem task;
  final ScheduleTaskStatus status;
  final int pointsAwarded;
  final int pointsDeducted;

  const ScheduleEntry({
    required this.task,
    required this.status,
    this.pointsAwarded = 0,
    this.pointsDeducted = 0,
  });
}

class LioniaState extends ChangeNotifier {
  static const String _prefsStateKey = 'lionia_local_state_v1';
  static const String _prefsUsernameKey = 'lionia_saved_username';
  static const String _prefsDisplayNameKey = 'lionia_saved_display_name';
  static const String _prefsRememberKey = 'lionia_remember_me';
  static const String _prefsSessionKey = 'lionia_cloud_session_v1';
  static const String _prefsCipherKey = 'lionia_cloud_cipher_v1';

  AppSettings _settings = const AppSettings();
  int _pointsBalance = 0;
  int _manualDeductedPoints = 0;
  List<TaskItem> _tasks = [];
  List<SubtaskItem> _subtasks = [];
  List<TaskCompletionRecord> _completions = [];
  List<TaskExpirationRecord> _expirations = [];
  List<StoreItem> _storeItems = [];
  List<PurchaseRecord> _purchases = [];
  List<FocusSessionRecord> _focusSessions = [];

  CloudSession? _session;
  E2ECipher? _cipher;
  String _savedUsername = '';
  String _displayName = '';
  bool _rememberMe = true;
  bool _syncing = false;
  String? _lastSyncMessage;
  DateTime? _lastAutoSyncAt;
  Timer? _pushDebounce;

  AppSettings get settings => _settings;
  AppStrings get strings => AppStrings(_settings.language);
  int get pointsBalance => _pointsBalance;
  List<TaskItem> get tasks => List.unmodifiable(_tasks);
  List<TaskItem> get activeTasks => _tasks
      .where((t) => !isTaskCompletedCurrentPeriod(t) && !isTaskExpiredCurrentPeriod(t))
      .toList();
  List<SubtaskItem> get subtasks => List.unmodifiable(_subtasks);
  List<TaskCompletionRecord> get completions => List.unmodifiable(_completions);
  List<TaskExpirationRecord> get expirations => List.unmodifiable(_expirations);
  List<StoreItem> get storeItems => List.unmodifiable(_storeItems);
  List<PurchaseRecord> get purchases => List.unmodifiable(_purchases);
  List<FocusSessionRecord> get focusSessions => List.unmodifiable(_focusSessions);

  CloudSession? get session => _session;
  bool get isLoggedIn => _session != null;
  bool get hasCipher => _cipher != null;
  String get savedUsername => _savedUsername;
  String get displayName => _displayName;
  bool get rememberMe => _rememberMe;
  bool get syncing => _syncing;
  String? get lastSyncMessage => _lastSyncMessage;

  String _newId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final rand = Random.secure().nextInt(9999);
    return '$now-$rand';
  }

  Future<void> init() async {
    await loadLocal();
    if (isLoggedIn && hasCipher && AppConfig.isCloudConfigured) {
      unawaited(syncOnResume(force: true));
    }
  }

  Future<void> loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _rememberMe = prefs.getBool(_prefsRememberKey) ?? true;
      _savedUsername = prefs.getString(_prefsUsernameKey) ?? '';
      _displayName = prefs.getString(_prefsDisplayNameKey) ?? '';
      final raw = prefs.getString(_prefsStateKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _applyStateMap(map);
      }
      if (_rememberMe) {
        final rawSession = prefs.getString(_prefsSessionKey);
        final rawKey = prefs.getString(_prefsCipherKey);
        if (rawSession != null && rawSession.isNotEmpty && rawKey != null && rawKey.isNotEmpty) {
          final sessMap = jsonDecode(rawSession) as Map<String, dynamic>;
          final restored = CloudSession.fromJson(sessMap);
          if (restored.userUuid.isNotEmpty && restored.accessToken.isNotEmpty) {
            _session = restored;
            _cipher = await E2ECipher.fromRawKeyBase64(rawKey);
          }
        }
      }
      processExpirations();
      processStoreResets();
    } catch (_) {}
    notifyListeners();
  }

  void _applyStateMap(Map<String, dynamic> map) {
    if (map['settings'] is Map<String, dynamic>) {
      _settings = AppSettings.fromJson(map['settings'] as Map<String, dynamic>);
    }
    _pointsBalance = (map['points_balance'] as num?)?.toInt() ?? 0;
    _manualDeductedPoints = (map['manual_deducted_points'] as num?)?.toInt() ?? 0;
    _tasks = _decodeList(map['tasks'], (m) => TaskItem.fromJson(m));
    _subtasks = _decodeList(map['subtasks'], (m) => SubtaskItem.fromJson(m));
    _completions = _decodeList(map['completions'], (m) => TaskCompletionRecord.fromJson(m));
    _expirations = _decodeList(map['expirations'], (m) => TaskExpirationRecord.fromJson(m));
    _storeItems = _decodeList(map['store_items'], (m) => StoreItem.fromJson(m));
    _purchases = _decodeList(map['purchases'], (m) => PurchaseRecord.fromJson(m));
    _focusSessions = _decodeList(map['focus_sessions'], (m) => FocusSessionRecord.fromJson(m));
  }

  List<T> _decodeList<T>(dynamic raw, T Function(Map<String, dynamic>) fromJson) {
    if (raw is! List) return [];
    return raw.whereType<Map<String, dynamic>>().map(fromJson).toList();
  }

  Future<void> _saveLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'settings': _settings.toJson(),
        'points_balance': _pointsBalance,
        'manual_deducted_points': _manualDeductedPoints,
        'tasks': _tasks.map((e) => e.toJson()).toList(),
        'subtasks': _subtasks.map((e) => e.toJson()).toList(),
        'completions': _completions.map((e) => e.toJson()).toList(),
        'expirations': _expirations.map((e) => e.toJson()).toList(),
        'store_items': _storeItems.map((e) => e.toJson()).toList(),
        'purchases': _purchases.map((e) => e.toJson()).toList(),
        'focus_sessions': _focusSessions.map((e) => e.toJson()).toList(),
      };
      await prefs.setString(_prefsStateKey, jsonEncode(payload));
    } catch (_) {}
  }

  void _onMutated({bool sync = true}) {
    _saveLocal();
    notifyListeners();
    if (sync && _session != null && _cipher != null && AppConfig.isCloudConfigured) {
      _pushDebounce?.cancel();
      _pushDebounce = Timer(const Duration(seconds: 2), () {
        _pushInBackground();
      });
    }
  }

  Future<void> _pushInBackground() async {
    if (_session == null || _cipher == null || !AppConfig.isCloudConfigured) return;
    try {
      final svc = SupabaseSyncService(
        supabaseUrl: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
      );
      await svc.pushAll(
        session: _session!,
        cipher: _cipher!,
        settings: _settings.copyWith(pointsBalance: _pointsBalance),
        tasks: _tasks,
        subtasks: _subtasks,
        storeItems: _storeItems,
        focusSessions: _focusSessions,
        completions: _completions,
        expirations: _expirations,
        purchases: _purchases,
      );
    } catch (_) {}
  }

  // ---- Auth & Cloud Sync ----

  Future<void> signInAndSync({
    required String username,
    required String password,
    String displayName = '',
    bool register = false,
    bool rememberMe = true,
  }) async {
    if (!AppConfig.isCloudConfigured) {
      throw StateError(strings.tr('cloud_not_configured'));
    }
    _syncing = true;
    _lastSyncMessage = strings.tr('syncing_cloud');
    notifyListeners();

    try {
      final cleanUser = username.trim();
      final svc = SupabaseSyncService(
        supabaseUrl: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
      );
      final session = register
          ? await svc.signUpWithUsername(cleanUser, password)
          : await svc.signInWithUsername(cleanUser, password);
      final cipher = await svc.getOrCreateCipher(session, password);

      _session = session;
      _cipher = cipher;
      _rememberMe = rememberMe;
      _savedUsername = rememberMe ? cleanUser : '';
      if (displayName.trim().isNotEmpty) {
        _displayName = displayName.trim();
      } else if (_displayName.isEmpty) {
        _displayName = cleanUser;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsRememberKey, rememberMe);
      await prefs.setString(_prefsUsernameKey, _savedUsername);
      await prefs.setString(_prefsDisplayNameKey, _displayName);
      if (rememberMe) {
        await prefs.setString(_prefsSessionKey, jsonEncode(session.toJson()));
        await prefs.setString(_prefsCipherKey, await cipher.exportKeyBase64());
      } else {
        await prefs.remove(_prefsSessionKey);
        await prefs.remove(_prefsCipherKey);
      }

      final bundle = await svc.pullAll(session, cipher);
      final mergedCount = _mergeCloudBundle(bundle);
      processExpirations();
      processStoreResets();

      final pushedCount = await svc.pushAll(
        session: session,
        cipher: cipher,
        settings: _settings.copyWith(pointsBalance: _pointsBalance),
        tasks: _tasks,
        subtasks: _subtasks,
        storeItems: _storeItems,
        focusSessions: _focusSessions,
        completions: _completions,
        expirations: _expirations,
        purchases: _purchases,
      );

      _lastSyncMessage = strings.tr('sync_ok', {
        'pulled': '$mergedCount',
        'pushed': '$pushedCount',
      });
      await _saveLocal();
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  Future<void> syncNow({String? password}) async {
    if (_session == null || !AppConfig.isCloudConfigured) {
      throw StateError(strings.tr('cloud_not_configured'));
    }
    _syncing = true;
    notifyListeners();
    try {
      final svc = SupabaseSyncService(
        supabaseUrl: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
      );
      if (_cipher == null) {
        if (password == null || password.length < 4) {
          throw StateError(strings.tr('sync_password_required'));
        }
        _cipher = await svc.getOrCreateCipher(_session!, password);
      }
      final bundle = await svc.pullAll(_session!, _cipher!);
      final pulled = _mergeCloudBundle(bundle);
      final pushed = await svc.pushAll(
        session: _session!,
        cipher: _cipher!,
        settings: _settings.copyWith(pointsBalance: _pointsBalance),
        tasks: _tasks,
        subtasks: _subtasks,
        storeItems: _storeItems,
        focusSessions: _focusSessions,
        completions: _completions,
        expirations: _expirations,
        purchases: _purchases,
      );
      _lastSyncMessage = strings.tr('sync_ok', {
        'pulled': '$pulled',
        'pushed': '$pushed',
      });
      _lastAutoSyncAt = DateTime.now();
      await _saveLocal();
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  Future<bool> syncOnResume({bool force = false, DateTime? nowOverride}) async {
    if (!isLoggedIn || !hasCipher || !AppConfig.isCloudConfigured || _syncing) {
      return false;
    }
    final now = nowOverride ?? DateTime.now();
    if (!force &&
        _lastAutoSyncAt != null &&
        now.difference(_lastAutoSyncAt!) < const Duration(seconds: 15)) {
      return false;
    }
    _lastAutoSyncAt = now;
    try {
      await syncNow();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncOnPause() async {
    _pushDebounce?.cancel();
    if (!isLoggedIn || !hasCipher || !AppConfig.isCloudConfigured) return;
    if (_syncing) return;
    try {
      await _pushInBackground();
    } catch (_) {}
  }

  @visibleForTesting
  int mergeCloudBundleForTest(CloudPullBundle bundle) => _mergeCloudBundle(bundle);

  int _mergeCloudBundle(CloudPullBundle bundle) {
    var count = 0;
    if (bundle.settings != null) {
      _settings = bundle.settings!;
      count++;
    }

    final existingTaskByTitle = <String, TaskItem>{
      for (final t in _tasks) t.title.trim().toLowerCase(): t,
    };
    final existingTaskIds = {for (final t in _tasks) t.id};
    final taskIdMap = <String, String>{};

    for (final remote in bundle.tasks) {
      final key = remote.title.trim().toLowerCase();
      String? matchedId;
      if (existingTaskIds.contains(remote.id)) {
        matchedId = remote.id;
      } else if (key.isNotEmpty && existingTaskByTitle.containsKey(key)) {
        matchedId = existingTaskByTitle[key]!.id;
      }
      if (matchedId != null) {
        taskIdMap[remote.id] = matchedId;
        final localIdx = _tasks.indexWhere((t) => t.id == matchedId);
        if (localIdx != -1) {
          final local = _tasks[localIdx];
          if (remote.lastCompletedAt.isNotEmpty &&
              remote.lastCompletedAt.compareTo(local.lastCompletedAt) > 0) {
            _tasks[localIdx] = local.copyWith(
              streakCount: remote.streakCount,
              lastCompletedAt: remote.lastCompletedAt,
              deadlineAt: remote.deadlineAt,
              scheduledDate: remote.scheduledDate,
              latePenaltyPending: remote.latePenaltyPending,
            );
            count++;
          }
        }
        continue;
      }
      _tasks.add(remote);
      taskIdMap[remote.id] = remote.id;
      if (key.isNotEmpty) existingTaskByTitle[key] = remote;
      count++;
    }

    final existingSubKeys = {
      for (final s in _subtasks) '${s.taskId}:${s.title.trim().toLowerCase()}',
    };
    for (final s in bundle.subtasks) {
      final mappedTid = taskIdMap[s.taskId] ?? s.taskId;
      final k = '$mappedTid:${s.title.trim().toLowerCase()}';
      if (existingSubKeys.contains(k)) continue;
      _subtasks.add(s.copyWith(taskId: mappedTid));
      existingSubKeys.add(k);
      count++;
    }

    final existingItemsByName = {
      for (final i in _storeItems) i.name.trim().toLowerCase(): i,
    };
    for (final item in bundle.storeItems) {
      final k = item.name.trim().toLowerCase();
      if (k.isEmpty || existingItemsByName.containsKey(k)) continue;
      _storeItems.add(item);
      existingItemsByName[k] = item;
      count++;
    }

    final existingCompIds = {for (final c in _completions) c.id};
    final existingCompKeys = {for (final c in _completions) '${c.taskId}:${c.periodKey}'};
    for (final c in bundle.completions) {
      final mappedTid = taskIdMap[c.taskId] ?? c.taskId;
      final periodKey = '$mappedTid:${c.periodKey}';
      if (!existingCompIds.contains(c.id) && !existingCompKeys.contains(periodKey)) {
        _completions.add(c.copyWith(taskId: mappedTid));
        existingCompIds.add(c.id);
        existingCompKeys.add(periodKey);
        count++;
      }
    }

    final existingExpIds = {for (final e in _expirations) e.id};
    final existingExpKeys = {for (final e in _expirations) '${e.taskId}:${e.periodKey}'};
    for (final e in bundle.expirations) {
      final mappedTid = taskIdMap[e.taskId] ?? e.taskId;
      final periodKey = '$mappedTid:${e.periodKey}';
      if (!existingExpIds.contains(e.id) && !existingExpKeys.contains(periodKey)) {
        _expirations.add(e.copyWith(taskId: mappedTid));
        existingExpIds.add(e.id);
        existingExpKeys.add(periodKey);
        count++;
      }
    }

    final existingFocusIds = {for (final f in _focusSessions) f.id};
    for (final f in bundle.focusSessions) {
      if (!existingFocusIds.contains(f.id)) {
        _focusSessions.add(f);
        existingFocusIds.add(f.id);
        count++;
      }
    }

    final existingPurchaseIds = {for (final p in _purchases) p.id};
    for (final p in bundle.purchases) {
      if (!existingPurchaseIds.contains(p.id)) {
        _purchases.add(p);
        existingPurchaseIds.add(p.id);
        count++;
      }
    }

    if (bundle.settings?.pointsBalance != null) {
      _pointsBalance = max(0, bundle.settings!.pointsBalance!);
    } else {
      _recomputeBalanceFromLedger();
    }
    return count;
  }

  void _recomputeBalanceFromLedger() {
    final earnedTasks = _completions.fold<int>(0, (s, c) => s + c.pointsAwarded);
    final earnedFocus = _focusSessions.fold<int>(0, (s, f) => s + f.pointsAwarded);
    final penalized = _expirations.fold<int>(0, (s, e) => s + e.pointsDeducted);
    final spent = _purchases.fold<int>(0, (s, p) => s + p.costPoints);
    final computed = max(0, earnedTasks + earnedFocus - penalized - spent - _manualDeductedPoints);
    if (computed > _pointsBalance || _pointsBalance == 0) {
      _pointsBalance = computed;
    }
  }

  Future<void> logout() async {
    _pushDebounce?.cancel();
    _session = null;
    _cipher = null;
    _lastSyncMessage = null;
    _lastAutoSyncAt = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsSessionKey);
      await prefs.remove(_prefsCipherKey);
    } catch (_) {}
    notifyListeners();
  }

  // ---- Period & Date Helpers ----

  static String isoDateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String isoDateTimeStr(DateTime d) =>
      '${isoDateStr(d)}T${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static int isoWeekNumber(DateTime date) {
    final dayOfYear = int.parse(
      '${date.difference(DateTime(date.year, 1, 1)).inDays + 1}',
    );
    final woy = ((dayOfYear - date.weekday + 10) / 7).floor();
    if (woy < 1) return isoWeekNumber(DateTime(date.year - 1, 12, 31));
    if (woy > 52) {
      final dec31 = DateTime(date.year, 12, 31);
      if (dec31.weekday < 4) return 1;
    }
    return woy;
  }

  static String taskPeriodKey(
    String frequency,
    List<int> weekdays,
    DateTime refDate,
  ) {
    if (frequency == 'weekly' && weekdays.isNotEmpty) {
      return isoDateStr(refDate);
    }
    switch (frequency) {
      case 'weekly':
        final wk = isoWeekNumber(refDate).toString().padLeft(2, '0');
        return '${refDate.year}-W$wk';
      case 'monthly':
        return '${refDate.year}-${refDate.month.toString().padLeft(2, '0')}';
      case 'annual':
        return '${refDate.year}';
      default:
        return isoDateStr(refDate);
    }
  }

  static DateTime advanceTaskDeadline(
    DateTime dt,
    String frequency, {
    List<int> weekdays = const [],
    int? anchorDay,
  }) {
    if (frequency == 'weekly' && weekdays.isNotEmpty) {
      var candidate = dt.add(const Duration(days: 1));
      for (var i = 0; i < 8; i++) {
        if (weekdays.contains(candidate.weekday)) return candidate;
        candidate = candidate.add(const Duration(days: 1));
      }
    }
    switch (frequency) {
      case 'weekly':
        return dt.add(const Duration(days: 7));
      case 'monthly':
        final nextMonth = dt.month == 12 ? 1 : dt.month + 1;
        final nextYear = dt.month == 12 ? dt.year + 1 : dt.year;
        final daysInMonth = DateTime(nextYear, nextMonth + 1, 0).day;
        final day = min(anchorDay ?? dt.day, daysInMonth);
        return DateTime(nextYear, nextMonth, day, dt.hour, dt.minute);
      case 'annual':
        final nextYear = dt.year + 1;
        final daysInMonth = DateTime(nextYear, dt.month + 1, 0).day;
        final day = min(anchorDay ?? dt.day, daysInMonth);
        return DateTime(nextYear, dt.month, day, dt.hour, dt.minute);
      default:
        return dt.add(const Duration(days: 1));
    }
  }

  static DateTime? parseIsoDateTime(String raw) {
    if (raw.trim().isEmpty) return null;
    try {
      return DateTime.parse(raw.trim()).toLocal();
    } catch (_) {
      return null;
    }
  }

  // ---- Task & Subtask Operations ----

  List<SubtaskItem> subtasksForTask(String taskId) =>
      _subtasks.where((s) => s.taskId == taskId).toList();

  bool hasIncompleteSubtasks(String taskId) =>
      _subtasks.any((s) => s.taskId == taskId && !s.completed);

  bool isTaskCompletedCurrentPeriod(TaskItem task, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final key = taskPeriodKey(task.frequency, task.weekdays, now);
    return _completions.any((c) => c.taskId == task.id && c.periodKey == key);
  }

  bool isTaskExpiredCurrentPeriod(TaskItem task, {DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final dl = parseIsoDateTime(task.deadlineAt);
    if (!task.isRecurring) {
      if (_expirations.any((e) => e.taskId == task.id)) return true;
      if (dl == null) return false;
      final key = taskPeriodKey(task.frequency, task.weekdays, dl);
      return now.isAfter(dl) &&
          !_completions.any((c) => c.taskId == task.id && c.periodKey == key);
    }
    final nowKey = taskPeriodKey(task.frequency, task.weekdays, now);
    if (_expirations.any((e) => e.taskId == task.id && e.periodKey == nowKey)) {
      return true;
    }
    if (dl == null) return false;
    final key = taskPeriodKey(task.frequency, task.weekdays, dl);
    return now.isAfter(dl) &&
        !_completions.any((c) => c.taskId == task.id && c.periodKey == key);
  }

  TaskItem createTask({
    required String title,
    String description = '',
    String frequency = 'daily',
    String priority = 'medium',
    String icon = '📝',
    int points = 10,
    String scheduledDate = '',
    String scheduledTime = '',
    bool latePenaltyEnabled = false,
    int latePenaltyPoints = 0,
    bool expirePenaltyEnabled = false,
    int expirePenaltyPoints = 0,
    String deadlineAt = '',
    bool isRecurring = false,
    String category = '',
    List<int> weekdays = const [],
    List<({String title, String deadlineAt})> initialSubtasks = const [],
  }) {
    final cleanWeekdays = frequency == 'weekly' ? (List<int>.from(weekdays)..sort()) : <int>[];
    final task = TaskItem(
      id: _newId(),
      title: title.trim(),
      description: description.trim(),
      frequency: frequency,
      priority: priority,
      icon: icon,
      points: max(0, points),
      scheduledDate: scheduledDate.isNotEmpty
          ? scheduledDate
          : (deadlineAt.length >= 10 ? deadlineAt.substring(0, 10) : ''),
      scheduledTime: scheduledTime,
      latePenaltyEnabled: latePenaltyEnabled,
      latePenaltyPoints: max(0, latePenaltyPoints),
      expirePenaltyEnabled: expirePenaltyEnabled,
      expirePenaltyPoints: max(0, expirePenaltyPoints),
      deadlineAt: deadlineAt,
      isRecurring: isRecurring,
      category: category.trim(),
      weekdays: cleanWeekdays,
      createdAt: DateTime.now().toIso8601String(),
    );
    _tasks.insert(0, task);
    for (final sub in initialSubtasks) {
      if (sub.title.trim().isNotEmpty) {
        _subtasks.add(SubtaskItem(
          id: _newId(),
          taskId: task.id,
          title: sub.title.trim(),
          deadlineAt: sub.deadlineAt,
          createdAt: DateTime.now().toIso8601String(),
        ));
      }
    }
    _onMutated();
    return task;
  }

  void updateTask(
    TaskItem updated, {
    List<SubtaskItem>? replaceSubtasks,
  }) {
    final idx = _tasks.indexWhere((t) => t.id == updated.id);
    if (idx == -1) return;
    final cleanWeekdays =
        updated.frequency == 'weekly' ? (List<int>.from(updated.weekdays)..sort()) : <int>[];
    _tasks[idx] = updated.copyWith(
      weekdays: cleanWeekdays,
      scheduledDate: updated.deadlineAt.length >= 10
          ? updated.deadlineAt.substring(0, 10)
          : updated.scheduledDate,
    );
    if (replaceSubtasks != null) {
      _subtasks.removeWhere((s) => s.taskId == updated.id);
      _subtasks.addAll(replaceSubtasks.map((s) => s.copyWith(taskId: updated.id)));
    }
    _onMutated();
  }

  void deleteTask(String taskId) {
    _tasks.removeWhere((t) => t.id == taskId);
    _subtasks.removeWhere((s) => s.taskId == taskId);
    _onMutated();
  }

  SubtaskItem addSubtask(String taskId, String title, {String deadlineAt = ''}) {
    final sub = SubtaskItem(
      id: _newId(),
      taskId: taskId,
      title: title.trim(),
      deadlineAt: deadlineAt,
      createdAt: DateTime.now().toIso8601String(),
    );
    _subtasks.add(sub);
    _onMutated();
    return sub;
  }

  void setSubtaskCompleted(String subtaskId, bool completed) {
    final idx = _subtasks.indexWhere((s) => s.id == subtaskId);
    if (idx == -1) return;
    _subtasks[idx] = _subtasks[idx].copyWith(
      completed: completed,
      completedAt: completed ? DateTime.now().toIso8601String() : '',
    );
    _onMutated();
  }

  void deleteSubtask(String subtaskId) {
    _subtasks.removeWhere((s) => s.id == subtaskId);
    _onMutated();
  }

  int setTaskCompleted(
    String taskId,
    bool completed, {
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) throw StateError('Task not found.');
    var task = _tasks[idx];
    final periodKey = taskPeriodKey(task.frequency, task.weekdays, now);
    final existingIdx = _completions.indexWhere(
      (c) => c.taskId == taskId && c.periodKey == periodKey,
    );

    if (completed && existingIdx == -1) {
      if (hasIncompleteSubtasks(taskId)) {
        throw StateError('Complete all subtasks before completing the main task.');
      }

      var penalty = 0;
      if (task.latePenaltyEnabled) {
        var isLate = task.latePenaltyPending;
        if (!isLate && task.deadlineAt.isNotEmpty) {
          final dl = parseIsoDateTime(task.deadlineAt);
          if (dl != null && now.isAfter(dl)) {
            isLate = true;
          }
        }
        if (isLate) {
          penalty = min(task.points, max(0, task.latePenaltyPoints));
        }
      }
      final awarded = max(0, task.points - penalty);
      _pointsBalance += awarded;

      _completions.insert(
        0,
        TaskCompletionRecord(
          id: _newId(),
          taskId: task.id,
          taskTitle: task.title,
          taskIcon: task.icon,
          taskPriority: task.priority,
          taskFrequency: task.frequency,
          isRecurring: task.isRecurring,
          periodKey: periodKey,
          pointsAwarded: awarded,
          penaltyApplied: penalty,
          completedAt: now.toIso8601String(),
        ),
      );

      var nextDeadline = task.deadlineAt;
      var nextSchedDate = task.scheduledDate;
      if (task.isRecurring && task.deadlineAt.isNotEmpty) {
        final dl = parseIsoDateTime(task.deadlineAt);
        if (dl != null) {
          final advanced = advanceTaskDeadline(
            dl,
            task.frequency,
            weekdays: task.weekdays,
            anchorDay: dl.day,
          );
          nextDeadline = isoDateTimeStr(advanced);
          nextSchedDate = isoDateStr(advanced);
        }
      }

      _tasks[idx] = task.copyWith(
        streakCount: task.streakCount + 1,
        lastCompletedAt: now.toIso8601String(),
        latePenaltyPending: false,
        deadlineAt: nextDeadline,
        scheduledDate: nextSchedDate,
      );
      _onMutated();
      return _pointsBalance;
    }

    if (!completed && existingIdx != -1) {
      final rec = _completions.removeAt(existingIdx);
      _pointsBalance = max(0, _pointsBalance - rec.pointsAwarded);
      _tasks[idx] = task.copyWith(
        streakCount: max(0, task.streakCount - 1),
      );
      _onMutated();
    }
    return _pointsBalance;
  }

  int processExpirations({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    var applied = 0;
    var changed = false;

    for (var i = 0; i < _tasks.length; i++) {
      var task = _tasks[i];
      final dl = parseIsoDateTime(task.deadlineAt);
      if (dl == null || now.isBefore(dl)) continue;

      final periodKey = taskPeriodKey(task.frequency, task.weekdays, dl);
      final isCompleted = _completions.any(
        (c) => c.taskId == task.id && c.periodKey == periodKey,
      );

      if (!isCompleted) {
        final alreadyExpired = _expirations.any(
          (e) => e.taskId == task.id && e.periodKey == periodKey,
        );
        if (!alreadyExpired) {
          final deduct = task.expirePenaltyEnabled ? max(0, task.expirePenaltyPoints) : 0;
          _expirations.insert(
            0,
            TaskExpirationRecord(
              id: _newId(),
              taskId: task.id,
              taskTitle: task.title,
              taskIcon: task.icon,
              taskPriority: task.priority,
              taskFrequency: task.frequency,
              deadlineAt: task.deadlineAt,
              periodKey: periodKey,
              pointsDeducted: deduct,
              appliedAt: now.toIso8601String(),
            ),
          );
          if (deduct > 0) {
            _pointsBalance = max(0, _pointsBalance - deduct);
            applied++;
          }
          changed = true;
        }
        task = task.copyWith(
          streakCount: 0,
          latePenaltyPending: task.isRecurring && task.latePenaltyEnabled
              ? true
              : task.latePenaltyPending,
        );
        _tasks[i] = task;
        changed = true;
      }

      if (task.isRecurring) {
        var nextDl = dl;
        final anchor = dl.day;
        var missedIntermediate = false;
        for (var step = 0; step < 5000; step++) {
          if (nextDl.isAfter(now)) break;
          final cand = advanceTaskDeadline(
            nextDl,
            task.frequency,
            weekdays: task.weekdays,
            anchorDay: anchor,
          );
          if (!cand.isAfter(nextDl)) break;
          nextDl = cand;
          if (!nextDl.isAfter(now) && !missedIntermediate) {
            final candKey = taskPeriodKey(task.frequency, task.weekdays, nextDl);
            final candComp = _completions.any(
              (c) => c.taskId == task.id && c.periodKey == candKey,
            );
            if (!candComp) missedIntermediate = true;
          }
        }
        _tasks[i] = _tasks[i].copyWith(
          deadlineAt: isoDateTimeStr(nextDl),
          scheduledDate: isoDateStr(nextDl),
          streakCount: missedIntermediate ? 0 : _tasks[i].streakCount,
        );
        changed = true;
      }
    }

    if (changed) {
      _saveLocal();
    }
    return applied;
  }

  // ---- Focus ----

  void completeFocusSession({
    String? taskId,
    String taskTitle = '',
    required int durationMinutes,
    required int pointsAwarded,
  }) {
    final pts = max(0, pointsAwarded);
    _pointsBalance += pts;
    _focusSessions.insert(
      0,
      FocusSessionRecord(
        id: _newId(),
        taskId: taskId,
        taskTitle: taskTitle,
        durationMinutes: durationMinutes,
        pointsAwarded: pts,
        completedAt: DateTime.now().toIso8601String(),
      ),
    );
    _onMutated();
  }

  // ---- Store ----

  void processStoreResets({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    var changed = false;
    for (var i = 0; i < _storeItems.length; i++) {
      final item = _storeItems[i];
      if (item.maxQuantity <= 0 || item.resetIntervalValue <= 0) continue;
      final last = parseIsoDateTime(item.lastResetAt);
      if (last == null) {
        _storeItems[i] = item.copyWith(lastResetAt: now.toIso8601String());
        changed = true;
        continue;
      }
      Duration dur;
      switch (item.resetIntervalUnit) {
        case 'hours':
          dur = Duration(hours: item.resetIntervalValue);
          break;
        case 'weeks':
          dur = Duration(days: item.resetIntervalValue * 7);
          break;
        case 'months':
          dur = Duration(days: item.resetIntervalValue * 30);
          break;
        default:
          dur = Duration(days: item.resetIntervalValue);
      }
      if (!now.isBefore(last.add(dur)) && item.remainingQuantity != item.maxQuantity) {
        _storeItems[i] = item.copyWith(
          remainingQuantity: item.maxQuantity,
          lastResetAt: now.toIso8601String(),
        );
        changed = true;
      }
    }
    if (changed) _saveLocal();
  }

  StoreItem createStoreItem({
    required String name,
    String description = '',
    String icon = '🎁',
    required int costPoints,
    int maxQuantity = 0,
    int resetIntervalValue = 0,
    String resetIntervalUnit = 'days',
  }) {
    final item = StoreItem(
      id: _newId(),
      name: name.trim(),
      description: description.trim(),
      icon: icon,
      costPoints: max(0, costPoints),
      maxQuantity: max(0, maxQuantity),
      remainingQuantity: max(0, maxQuantity),
      resetIntervalValue: max(0, resetIntervalValue),
      resetIntervalUnit: resetIntervalUnit,
      lastResetAt: DateTime.now().toIso8601String(),
    );
    _storeItems.insert(0, item);
    _onMutated();
    return item;
  }

  void updateStoreItem(StoreItem updated) {
    final idx = _storeItems.indexWhere((i) => i.id == updated.id);
    if (idx == -1) return;
    _storeItems[idx] = updated;
    _onMutated();
  }

  void deleteStoreItem(String itemId) {
    _storeItems.removeWhere((i) => i.id == itemId);
    _onMutated();
  }

  void redeemStoreItem(String itemId) {
    final idx = _storeItems.indexWhere((i) => i.id == itemId);
    if (idx == -1) throw StateError('Item not found.');
    final item = _storeItems[idx];
    if (item.maxQuantity > 0 && item.remainingQuantity <= 0) {
      throw StateError('Out of stock.');
    }
    if (_pointsBalance < item.costPoints) {
      throw StateError('Insufficient points.');
    }
    _pointsBalance -= item.costPoints;
    if (item.maxQuantity > 0) {
      _storeItems[idx] = item.copyWith(remainingQuantity: item.remainingQuantity - 1);
    }
    _purchases.insert(
      0,
      PurchaseRecord(
        id: _newId(),
        itemId: item.id,
        itemName: item.name,
        costPoints: item.costPoints,
        purchasedAt: DateTime.now().toIso8601String(),
      ),
    );
    _onMutated();
  }

  // ---- Settings & Points ----

  void updateSettings(AppSettings updated) {
    _settings = updated;
    NotificationService.instance.schedulePeriodic(
      enabled: updated.notifyEnabled,
      title: strings.tr('notify_test_title'),
      body: strings.tr('notify_test_body'),
      intervalMinutes: updated.notifyIntervalMinutes,
    );
    _onMutated();
  }

  void deductPoints(int amount) {
    if (amount <= 0) return;
    final actual = min(_pointsBalance, amount);
    _pointsBalance = max(0, _pointsBalance - actual);
    _manualDeductedPoints += actual;
    _onMutated();
  }

  // ---- Dashboard ----

  DashboardStats computeDashboardStats() {
    final compCount = _completions.length;
    final expCount = _expirations.length;
    final totalOutcomes = compCount + expCount;
    final rate = totalOutcomes > 0 ? (compCount / totalOutcomes) * 100.0 : 0.0;
    final earned = _completions.fold<int>(0, (s, c) => s + c.pointsAwarded) +
        _focusSessions.fold<int>(0, (s, f) => s + f.pointsAwarded);
    final penalized = _expirations.fold<int>(0, (s, e) => s + e.pointsDeducted) +
        _completions.fold<int>(0, (s, c) => s + c.penaltyApplied);
    final spent = _purchases.fold<int>(0, (s, p) => s + p.costPoints);
    final focusMins = _focusSessions.fold<int>(0, (s, f) => s + f.durationMinutes);

    final byFreq = <String, int>{
      'daily': 0,
      'weekly': 0,
      'monthly': 0,
      'annual': 0,
    };
    final byCat = <String, int>{};
    for (final t in _tasks) {
      byFreq[t.frequency] = (byFreq[t.frequency] ?? 0) + 1;
      final cat = t.category.trim().isEmpty ? strings.tr('category_none') : t.category.trim();
      byCat[cat] = (byCat[cat] ?? 0) + 1;
    }

    return DashboardStats(
      totalActiveTasks: activeTasks.length,
      completedCount: compCount,
      expiredCount: expCount,
      completionRate: rate,
      pointsBalance: _pointsBalance,
      pointsEarned: earned,
      pointsPenalized: penalized,
      pointsSpent: spent,
      focusSessionsCount: _focusSessions.length,
      focusMinutesTotal: focusMins,
      byFrequency: byFreq,
      byCategory: byCat,
    );
  }

  // ---- Schedule / Agenda ----

  List<ScheduleEntry> scheduleForDate(DateTime day) {
    final targetDateStr = isoDateStr(day);
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final dayOnly = DateTime(day.year, day.month, day.day);
    final result = <ScheduleEntry>[];

    for (final task in _tasks) {
      final matchesDirect = task.scheduledDate == targetDateStr ||
          (task.deadlineAt.length >= 10 && task.deadlineAt.substring(0, 10) == targetDateStr);

      var matchesRecurring = false;
      if (task.isRecurring) {
        final created = parseIsoDateTime(task.createdAt);
        final createdDate = created != null
            ? DateTime(created.year, created.month, created.day)
            : todayOnly;
        if (!dayOnly.isBefore(createdDate)) {
          if (task.frequency == 'daily') {
            matchesRecurring = true;
          } else if (task.frequency == 'weekly') {
            if (task.weekdays.isNotEmpty) {
              matchesRecurring = task.weekdays.contains(day.weekday);
            } else {
              final dl = parseIsoDateTime(task.deadlineAt);
              matchesRecurring = dl != null && dl.weekday == day.weekday;
            }
          } else if (task.frequency == 'monthly') {
            final dl = parseIsoDateTime(task.deadlineAt);
            matchesRecurring = dl != null && dl.day == day.day;
          } else if (task.frequency == 'annual') {
            final dl = parseIsoDateTime(task.deadlineAt);
            matchesRecurring = dl != null && dl.month == day.month && dl.day == day.day;
          }
        }
      }

      if (!matchesDirect && !matchesRecurring) continue;

      final periodKey = taskPeriodKey(task.frequency, task.weekdays, day);
      final comp = _completions.where((c) => c.taskId == task.id && c.periodKey == periodKey).firstOrNull;
      if (comp != null) {
        result.add(ScheduleEntry(
          task: task,
          status: ScheduleTaskStatus.completed,
          pointsAwarded: comp.pointsAwarded,
        ));
        continue;
      }
      final exp = _expirations.where((e) => e.taskId == task.id && e.periodKey == periodKey).firstOrNull;
      if (exp != null) {
        result.add(ScheduleEntry(
          task: task,
          status: ScheduleTaskStatus.expired,
          pointsDeducted: exp.pointsDeducted,
        ));
        continue;
      }
      if (dayOnly.isBefore(todayOnly)) {
        result.add(ScheduleEntry(task: task, status: ScheduleTaskStatus.missed));
      } else {
        result.add(ScheduleEntry(
          task: task,
          status: ScheduleTaskStatus.pending,
          pointsAwarded: task.points,
        ));
      }
    }
    return result;
  }

  // ---- Encrypted Portable Backup (LIONIA_BK1) ----

  Future<Uint8List> exportBackupBytes(String password) async {
    final payload = {
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'points_balance': _pointsBalance,
      'settings': _settings.toJson(),
      'tasks': _tasks
          .map((t) => {
                'orig_id': t.id,
                ...t.toJson(),
              })
          .toList(),
      'subtasks': _subtasks
          .map((s) => {
                'orig_task_id': s.taskId,
                'title': s.title,
                'deadline_at': s.deadlineAt,
                'completed': s.completed,
              })
          .toList(),
      'store_items': _storeItems.map((i) => i.toJson()).toList(),
      'focus_sessions': _focusSessions.map((f) => f.toJson()).toList(),
      'purchases': _purchases.map((p) => p.toJson()).toList(),
    };
    final raw = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
    return BackupCipher.encryptBackupBytes(raw, password);
  }

  Future<({int tasks, int subtasks, int items})> importBackupBytes(
    Uint8List blob,
    String password,
  ) async {
    final raw = await BackupCipher.decryptBackupBytes(blob, password);
    final payload = jsonDecode(utf8.decode(raw));
    if (payload is! Map<String, dynamic> || payload['version'] != 1) {
      throw const FormatException('Unsupported backup version.');
    }

    if (payload['settings'] is Map<String, dynamic>) {
      _settings = AppSettings.fromJson(payload['settings'] as Map<String, dynamic>);
    }

    final taskIdMap = <String, String>{};
    var tCount = 0;
    var sCount = 0;
    var iCount = 0;

    final rawTasks = payload['tasks'];
    if (rawTasks is List) {
      for (final rawT in rawTasks.whereType<Map<String, dynamic>>()) {
        final newId = _newId();
        final origId = rawT['orig_id']?.toString();
        final created = TaskItem.fromJson(rawT, overrideId: newId);
        _tasks.add(created);
        if (origId != null) taskIdMap[origId] = newId;
        tCount++;
      }
    }

    final rawSubs = payload['subtasks'];
    if (rawSubs is List) {
      for (final rawS in rawSubs.whereType<Map<String, dynamic>>()) {
        final origTid = rawS['orig_task_id']?.toString();
        final mappedTid = origTid != null ? taskIdMap[origTid] : null;
        if (mappedTid == null) continue;
        _subtasks.add(SubtaskItem.fromJson(
          rawS,
          overrideId: _newId(),
          overrideTaskId: mappedTid,
        ));
        sCount++;
      }
    }

    final rawItems = payload['store_items'];
    if (rawItems is List) {
      for (final rawI in rawItems.whereType<Map<String, dynamic>>()) {
        _storeItems.add(StoreItem.fromJson(rawI, overrideId: _newId()));
        iCount++;
      }
    }

    _onMutated();
    return (tasks: tCount, subtasks: sCount, items: iCount);
  }
}

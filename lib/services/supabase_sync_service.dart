import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'package:lionia_mobile/models/models.dart';
import 'package:lionia_mobile/security/e2e_cipher.dart';

class CloudSession {
  final String userUuid;
  final String email;
  final String accessToken;

  const CloudSession({
    required this.userUuid,
    required this.email,
    required this.accessToken,
  });

  Map<String, dynamic> toJson() => {
        'user_uuid': userUuid,
        'email': email,
        'access_token': accessToken,
      };

  factory CloudSession.fromJson(Map<String, dynamic> json) => CloudSession(
        userUuid: (json['user_uuid'] ?? '').toString(),
        email: (json['email'] ?? '').toString(),
        accessToken: (json['access_token'] ?? '').toString(),
      );
}

class CloudPullBundle {
  final AppSettings? settings;
  final List<TaskItem> tasks;
  final List<SubtaskItem> subtasks;
  final List<StoreItem> storeItems;
  final List<FocusSessionRecord> focusSessions;
  final List<TaskCompletionRecord> completions;
  final List<TaskExpirationRecord> expirations;
  final List<PurchaseRecord> purchases;
  final int totalRecords;

  const CloudPullBundle({
    this.settings,
    this.tasks = const [],
    this.subtasks = const [],
    this.storeItems = const [],
    this.focusSessions = const [],
    this.completions = const [],
    this.expirations = const [],
    this.purchases = const [],
    this.totalRecords = 0,
  });
}

class SupabaseSyncService {
  final String supabaseUrl;
  final String anonKey;

  SupabaseSyncService({required this.supabaseUrl, required this.anonKey}) {
    final clean = supabaseUrl.trim();
    if (!clean.startsWith('https://')) {
      throw ArgumentError('Supabase URL must use HTTPS.');
    }
  }

  String get _baseUrl => supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  static Future<String> usernameToCloudEmail(String username) async {
    final normalized = username.trim().toLowerCase();
    final hash = await Sha256().hash(utf8.encode(normalized));
    final hex = hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'lionia.${hex.substring(0, 24)}@lionia.app';
  }

  Future<CloudSession> signInWithUsername(String username, String password) async {
    final cloudEmail = await usernameToCloudEmail(username);
    return signIn(cloudEmail, password);
  }

  Future<CloudSession> signUpWithUsername(String username, String password) async {
    final cloudEmail = await usernameToCloudEmail(username);
    return signUp(cloudEmail, password);
  }

  Map<String, String> _headers([String? accessToken]) => {
        'apikey': anonKey,
        'Authorization': 'Bearer ${accessToken ?? anonKey}',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  Future<CloudSession> signIn(String email, String password) async {
    final resp = await http
        .post(
          Uri.parse('$_baseUrl/auth/v1/token?grant_type=password'),
          headers: _headers(),
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode >= 400) {
      throw Exception(_extractError(resp.body, resp.statusCode));
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final user = (data['user'] as Map<String, dynamic>?) ?? {};
    final token = (data['access_token'] ?? '').toString();
    if (token.isEmpty) {
      throw Exception('Invalid login response from Supabase.');
    }
    return CloudSession(
      userUuid: (user['id'] ?? '').toString(),
      email: (user['email'] ?? email.trim()).toString(),
      accessToken: token,
    );
  }

  Future<CloudSession> signUp(String email, String password) async {
    final resp = await http
        .post(
          Uri.parse('$_baseUrl/auth/v1/signup'),
          headers: _headers(),
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode >= 400) {
      throw Exception(_extractError(resp.body, resp.statusCode));
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final token = (data['access_token'] ?? '').toString();
    if (token.isEmpty) {
      throw Exception(
        'Account created. If email confirmation is enabled, verify your email before signing in.',
      );
    }
    final user = (data['user'] as Map<String, dynamic>?) ?? {};
    return CloudSession(
      userUuid: (user['id'] ?? '').toString(),
      email: (user['email'] ?? email.trim()).toString(),
      accessToken: token,
    );
  }

  String _extractError(String body, int code) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['error_description'] ?? decoded['msg'] ?? decoded['message'] ?? decoded['error'];
        if (msg != null) return '($code) $msg';
      }
    } catch (_) {}
    return 'Auth/Cloud error ($code)';
  }

  Future<E2ECipher> getOrCreateCipher(CloudSession session, String syncPassword) async {
    final uid = Uri.encodeComponent(session.userUuid);
    final resp = await http
        .get(
          Uri.parse('$_baseUrl/rest/v1/lionia_key_meta?user_id=eq.$uid&select=kdf_salt,kdf_iterations'),
          headers: _headers(session.accessToken),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode >= 400) {
      throw Exception('Failed to fetch key metadata (${resp.statusCode})');
    }
    final rows = jsonDecode(resp.body) as List<dynamic>;
    String saltB64;
    int iterations = E2ECipher.pbkdf2Iterations;
    if (rows.isNotEmpty) {
      final row = rows.first as Map<String, dynamic>;
      saltB64 = row['kdf_salt'].toString();
      iterations = (row['kdf_iterations'] as num?)?.toInt() ?? E2ECipher.pbkdf2Iterations;
    } else {
      final rng = Random.secure();
      final saltBytes = List<int>.generate(16, (_) => rng.nextInt(256));
      saltB64 = base64Url.encode(saltBytes);
      final createResp = await http
          .post(
            Uri.parse('$_baseUrl/rest/v1/lionia_key_meta'),
            headers: {
              ..._headers(session.accessToken),
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode({
              'user_id': session.userUuid,
              'kdf_salt': saltB64,
              'kdf_iterations': iterations,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (createResp.statusCode >= 400) {
        throw Exception('Failed to initialize key metadata (${createResp.statusCode})');
      }
    }
    return E2ECipher.fromPassword(
      password: syncPassword,
      saltB64: saltB64,
      iterations: iterations,
    );
  }

  Future<CloudPullBundle> pullAll(CloudSession session, E2ECipher cipher) async {
    final uid = Uri.encodeComponent(session.userUuid);
    final resp = await http
        .get(
          Uri.parse(
            '$_baseUrl/rest/v1/lionia_sync_records?user_id=eq.$uid&deleted=eq.false&select=entity_type,entity_id,payload_enc,updated_at',
          ),
          headers: _headers(session.accessToken),
        )
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode >= 400) {
      throw Exception('Sync pull failed (${resp.statusCode})');
    }
    final rows = jsonDecode(resp.body) as List<dynamic>;

    AppSettings? settings;
    final tasks = <TaskItem>[];
    final subtasks = <SubtaskItem>[];
    final storeItems = <StoreItem>[];
    final focusSessions = <FocusSessionRecord>[];
    final completions = <TaskCompletionRecord>[];
    final expirations = <TaskExpirationRecord>[];
    final purchases = <PurchaseRecord>[];
    var total = 0;

    for (final raw in rows) {
      if (raw is! Map<String, dynamic>) continue;
      final eType = (raw['entity_type'] ?? '').toString();
      final eId = (raw['entity_id'] ?? '').toString();
      final token = (raw['payload_enc'] ?? '').toString();
      if (eType.isEmpty || eId.isEmpty || token.isEmpty) continue;

      final ctx = '${session.userUuid}:$eType:$eId';
      final jsonStr = await cipher.decrypt(token, context: ctx);
      final obj = jsonDecode(jsonStr);
      if (obj is! Map<String, dynamic>) continue;
      total++;

      switch (eType) {
        case 'settings':
          settings = AppSettings.fromJson(obj);
          break;
        case 'task':
          tasks.add(TaskItem.fromJson(obj, overrideId: eId));
          break;
        case 'subtask':
          subtasks.add(SubtaskItem.fromJson(obj, overrideId: eId));
          break;
        case 'store_item':
          storeItems.add(StoreItem.fromJson(obj, overrideId: eId));
          break;
        case 'focus_session':
          focusSessions.add(FocusSessionRecord.fromJson(obj, overrideId: eId));
          break;
        case 'completion':
          completions.add(TaskCompletionRecord.fromJson(obj, overrideId: eId));
          break;
        case 'expiration':
          expirations.add(TaskExpirationRecord.fromJson(obj, overrideId: eId));
          break;
        case 'purchase':
          purchases.add(PurchaseRecord.fromJson(obj, overrideId: eId));
          break;
      }
    }

    return CloudPullBundle(
      settings: settings,
      tasks: tasks,
      subtasks: subtasks,
      storeItems: storeItems,
      focusSessions: focusSessions,
      completions: completions,
      expirations: expirations,
      purchases: purchases,
      totalRecords: total,
    );
  }

  Future<int> pushAll({
    required CloudSession session,
    required E2ECipher cipher,
    required AppSettings settings,
    required List<TaskItem> tasks,
    required List<SubtaskItem> subtasks,
    required List<StoreItem> storeItems,
    required List<FocusSessionRecord> focusSessions,
    required List<TaskCompletionRecord> completions,
    required List<TaskExpirationRecord> expirations,
    required List<PurchaseRecord> purchases,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final records = <Map<String, dynamic>>[];

    Future<void> pack(String entityType, String entityId, Map<String, dynamic> obj) async {
      final ctx = '${session.userUuid}:$entityType:$entityId';
      final token = await cipher.encrypt(jsonEncode(obj), context: ctx);
      records.add({
        'user_id': session.userUuid,
        'entity_type': entityType,
        'entity_id': entityId,
        'payload_enc': token,
        'deleted': false,
        'updated_at': nowIso,
      });
    }

    await pack('settings', 'main', settings.toJson());
    for (final t in tasks) {
      await pack('task', t.id, t.toJson());
    }
    for (final s in subtasks) {
      await pack('subtask', s.id, s.toJson());
    }
    for (final item in storeItems) {
      await pack('store_item', item.id, item.toJson());
    }
    for (final f in focusSessions) {
      await pack('focus_session', f.id, f.toJson());
    }
    for (final c in completions) {
      await pack('completion', c.id, c.toJson());
    }
    for (final e in expirations) {
      await pack('expiration', e.id, e.toJson());
    }
    for (final p in purchases) {
      await pack('purchase', p.id, p.toJson());
    }

    if (records.isNotEmpty) {
      final resp = await http
          .post(
            Uri.parse('$_baseUrl/rest/v1/lionia_sync_records?on_conflict=user_id,entity_type,entity_id'),
            headers: {
              ..._headers(session.accessToken),
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode(records),
          )
          .timeout(const Duration(seconds: 25));
      if (resp.statusCode >= 400) {
        throw Exception('Sync push failed (${resp.statusCode})');
      }
    }
    return records.length;
  }
}

import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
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
}

class SyncedTask {
  final String entityId;
  final String title;
  final String description;
  final String frequency;
  final String priority;
  final String icon;
  final int points;
  final String deadlineAt;
  final String category;
  final int streakCount;

  const SyncedTask({
    required this.entityId,
    required this.title,
    required this.description,
    required this.frequency,
    required this.priority,
    required this.icon,
    required this.points,
    required this.deadlineAt,
    required this.category,
    required this.streakCount,
  });
}

class SupabaseSyncService {
  final String supabaseUrl;
  final String anonKey;

  SupabaseSyncService({required this.supabaseUrl, required this.anonKey}) {
    if (!supabaseUrl.startsWith('https://')) {
      throw ArgumentError('Supabase URL must use HTTPS.');
    }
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
          Uri.parse('$supabaseUrl/auth/v1/token?grant_type=password'),
          headers: _headers(),
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode >= 400) {
      throw Exception('Auth failed (${resp.statusCode}): ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final user = (data['user'] as Map<String, dynamic>?) ?? {};
    return CloudSession(
      userUuid: (user['id'] ?? '').toString(),
      email: (user['email'] ?? email.trim()).toString(),
      accessToken: (data['access_token'] ?? '').toString(),
    );
  }

  Future<E2ECipher> getOrCreateCipher(CloudSession session, String syncPassword) async {
    final uid = Uri.encodeComponent(session.userUuid);
    final resp = await http
        .get(
          Uri.parse('$supabaseUrl/rest/v1/lionia_key_meta?user_id=eq.$uid&select=kdf_salt,kdf_iterations'),
          headers: _headers(session.accessToken),
        )
        .timeout(const Duration(seconds: 12));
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
      await http
          .post(
            Uri.parse('$supabaseUrl/rest/v1/lionia_key_meta'),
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
          .timeout(const Duration(seconds: 12));
    }
    return E2ECipher.fromPassword(
      password: syncPassword,
      saltB64: saltB64,
      iterations: iterations,
    );
  }

  Future<List<SyncedTask>> pullTasks(CloudSession session, E2ECipher cipher) async {
    final uid = Uri.encodeComponent(session.userUuid);
    final resp = await http
        .get(
          Uri.parse(
            '$supabaseUrl/rest/v1/lionia_sync_records?user_id=eq.$uid&entity_type=eq.task&deleted=eq.false&select=entity_id,payload_enc',
          ),
          headers: _headers(session.accessToken),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode >= 400) {
      throw Exception('Sync pull failed (${resp.statusCode})');
    }
    final rows = jsonDecode(resp.body) as List<dynamic>;
    final tasks = <SyncedTask>[];
    for (final raw in rows) {
      final row = raw as Map<String, dynamic>;
      final entityId = row['entity_id'].toString();
      final token = row['payload_enc'].toString();
      final ctx = '${session.userUuid}:task:$entityId';
      final jsonStr = await cipher.decrypt(token, context: ctx);
      final obj = jsonDecode(jsonStr) as Map<String, dynamic>;
      tasks.add(
        SyncedTask(
          entityId: entityId,
          title: (obj['title'] ?? '').toString(),
          description: (obj['description'] ?? '').toString(),
          frequency: (obj['frequency'] ?? 'daily').toString(),
          priority: (obj['priority'] ?? 'medium').toString(),
          icon: (obj['icon'] ?? '📝').toString(),
          points: (obj['points'] as num?)?.toInt() ?? 10,
          deadlineAt: (obj['deadline_at'] ?? '').toString(),
          category: (obj['category'] ?? '').toString(),
          streakCount: (obj['streak_count'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    return tasks;
  }
}

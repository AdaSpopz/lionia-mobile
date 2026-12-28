import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:lionia_mobile/config/app_config.dart';
import 'package:lionia_mobile/security/e2e_cipher.dart';
import 'package:lionia_mobile/services/supabase_sync_service.dart';
import 'package:lionia_mobile/services/updater_service.dart';

void main() {
  test('E2ECipher enc2\$ roundtrip and AAD context binding', () async {
    final saltB64 = base64Url.encode(List<int>.filled(16, 7));
    final cipher = await E2ECipher.fromPassword(
      password: 'StrongPassword123',
      saltB64: saltB64,
      iterations: 100000,
    );
    final token = await cipher.encrypt(
      '{"title":"Treinar"}',
      context: 'user-1:task:10',
    );
    expect(token.startsWith('enc2\$'), isTrue);
    final plain = await cipher.decrypt(token, context: 'user-1:task:10');
    expect(plain, '{"title":"Treinar"}');

    expect(
      () => cipher.decrypt(token, context: 'user-2:task:10'),
      throwsA(anything),
    );

    final exported = await cipher.exportKeyBase64();
    final restored = await E2ECipher.fromRawKeyBase64(exported);
    expect(await restored.decrypt(token, context: 'user-1:task:10'), '{"title":"Treinar"}');
  });

  test('BackupCipher LIONIA_BK1 roundtrip and wrong password rejection', () async {
    final payload = Uint8List.fromList(utf8.encode('{"version":1,"tasks":[]}'));
    final blob = await BackupCipher.encryptBackupBytes(
      payload,
      'BackupPass123',
      iterations: 100000,
    );
    expect(utf8.decode(blob.sublist(0, 10)), 'LIONIA_BK1');

    final decrypted = await BackupCipher.decryptBackupBytes(
      blob,
      'BackupPass123',
      iterations: 100000,
    );
    expect(utf8.decode(decrypted), '{"version":1,"tasks":[]}');

    expect(
      () => BackupCipher.decryptBackupBytes(blob, 'WrongPass', iterations: 100000),
      throwsA(isA<FormatException>()),
    );
  });

  test('UpdaterService SemVer comparison and AppConfig env', () {
    expect(UpdaterService.isNewerVersion('1.1.4', '1.1.3'), isTrue);
    expect(UpdaterService.isNewerVersion('1.1.4', '1.1.4'), isFalse);
    expect(UpdaterService.isNewerVersion('0.9.9', '1.1.4'), isFalse);
    expect(AppConfig.envName, 'prod');
    expect(
      AppConfig.updateManifestUrl,
      'https://github.com/AdaSpopz/lionia-mobile/releases/latest/download/version.json',
    );
  });

  test('UpdaterService parseManifest validates HTTPS and SHA-256', () {
    final validSha = List.filled(64, 'a').join();
    final ok = UpdaterService.parseManifest(
      jsonEncode({
        'version': '2.0.0',
        'download_url': 'https://github.com/AdaSpopz/lionia-mobile/releases/download/v2.0.0/lionia-mobile.apk',
        'sha256': validSha,
        'notes': 'Release 2.0.0',
      }),
      currentVersion: '1.1.3',
    );
    expect(ok, isNotNull);
    expect(ok!.version, '2.0.0');
    expect(ok.sha256, validSha);

    // Reject http://
    final badUrl = UpdaterService.parseManifest(
      jsonEncode({
        'version': '2.0.0',
        'download_url': 'http://example.com/app.apk',
        'sha256': validSha,
      }),
      currentVersion: '1.1.3',
    );
    expect(badUrl, isNull);

    // Reject invalid sha256
    final badSha = UpdaterService.parseManifest(
      jsonEncode({
        'version': '2.0.0',
        'download_url': 'https://example.com/app.apk',
        'sha256': '1234',
      }),
      currentVersion: '1.1.3',
    );
    expect(badSha, isNull);
  });

  test('usernameToCloudEmail normalizes and formats deterministic lionia.app email', () async {
    final e1 = await SupabaseSyncService.usernameToCloudEmail('Gustavo');
    final e2 = await SupabaseSyncService.usernameToCloudEmail('  gustavo  ');
    expect(e1, equals(e2));
    expect(e1, matches(RegExp(r'^lionia\.[0-9a-f]{24}@lionia\.app$')));
  });
}

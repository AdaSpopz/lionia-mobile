import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:lionia_mobile/config/app_config.dart';
import 'package:lionia_mobile/security/e2e_cipher.dart';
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
  });

  test('UpdaterService SemVer comparison and AppConfig env', () {
    expect(UpdaterService.isNewerVersion('1.0.1', '1.0.0'), isTrue);
    expect(UpdaterService.isNewerVersion('1.0.0', '1.0.0'), isFalse);
    expect(UpdaterService.isNewerVersion('0.9.9', '1.0.0'), isFalse);
    expect(AppConfig.envName, 'prod');
    expect(AppConfig.updateManifestUrl, endsWith('/updates/prod/version.json'));
  });
}

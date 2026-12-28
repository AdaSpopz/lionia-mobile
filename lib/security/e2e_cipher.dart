import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

/// Client-side E2E encryption compatible 1:1 with Lionia Desktop (`enc2$` + PBKDF2-HMAC-SHA256 + AES-256-GCM AAD).
class E2ECipher {
  static const int pbkdf2Iterations = 600000;
  static const int nonceBytes = 12;
  static const int macBytes = 16;

  final SecretKey _secretKey;
  final AesGcm _aesGcm = AesGcm.with256bits();

  E2ECipher._(this._secretKey);

  static Future<E2ECipher> fromPassword({
    required String password,
    required String saltB64,
    int iterations = pbkdf2Iterations,
  }) async {
    if (password.length < 4) {
      throw ArgumentError('Sync password must be at least 4 characters.');
    }
    final salt = base64Url.decode(base64Url.normalize(saltB64));
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations < 100000 ? 100000 : iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    return E2ECipher._(key);
  }

  Future<String> encrypt(String plaintext, {required String context}) async {
    final rng = Random.secure();
    final nonce = List<int>.generate(nonceBytes, (_) => rng.nextInt(256));
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(plaintext),
      secretKey: _secretKey,
      nonce: nonce,
      aad: utf8.encode(context),
    );
    final combined = <int>[
      ...secretBox.nonce,
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ];
    return 'enc2\$${base64Url.encode(combined)}';
  }

  Future<String> decrypt(String token, {required String context}) async {
    if (token.isEmpty) return '';
    if (!token.startsWith('enc2\$')) {
      throw const FormatException('Unsupported cipher format.');
    }
    final raw = base64Url.decode(base64Url.normalize(token.substring(5)));
    if (raw.length < nonceBytes + macBytes) {
      throw const FormatException('Corrupted encrypted payload.');
    }
    final nonce = raw.sublist(0, nonceBytes);
    final mac = Mac(raw.sublist(raw.length - macBytes));
    final cipherText = raw.sublist(nonceBytes, raw.length - macBytes);
    final secretBox = SecretBox(cipherText, nonce: nonce, mac: mac);
    final plainBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: _secretKey,
      aad: utf8.encode(context),
    );
    return utf8.decode(plainBytes);
  }
}

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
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

  static Future<E2ECipher> fromRawKeyBase64(String keyB64) async {
    final raw = base64Url.decode(base64Url.normalize(keyB64));
    if (raw.length != 32) {
      throw ArgumentError('Invalid raw key length.');
    }
    return E2ECipher._(SecretKey(raw));
  }

  Future<String> exportKeyBase64() async {
    final bytes = await _secretKey.extractBytes();
    return base64Url.encode(bytes);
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

/// Portable encrypted `.lionia-backup` format (`LIONIA_BK1`), compatible 1:1 with Lionia Desktop.
class BackupCipher {
  static final List<int> magicBytes = utf8.encode('LIONIA_BK1');
  static const int saltBytes = 16;
  static const int nonceBytes = 12;
  static const int macBytes = 16;
  static const int pbkdf2Iterations = 600000;

  static Future<Uint8List> encryptBackupBytes(
    Uint8List payload,
    String password, {
    int iterations = pbkdf2Iterations,
  }) async {
    if (password.length < 4) {
      throw ArgumentError('Backup password must be at least 4 characters.');
    }
    final rng = Random.secure();
    final salt = List<int>.generate(saltBytes, (_) => rng.nextInt(256));
    final nonce = List<int>.generate(nonceBytes, (_) => rng.nextInt(256));
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations < 100000 ? 100000 : iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(password: password, nonce: salt);
    final aesGcm = AesGcm.with256bits();
    final box = await aesGcm.encrypt(
      payload,
      secretKey: key,
      nonce: nonce,
      aad: magicBytes,
    );
    return Uint8List.fromList([
      ...magicBytes,
      ...salt,
      ...box.nonce,
      ...box.cipherText,
      ...box.mac.bytes,
    ]);
  }

  static Future<Uint8List> decryptBackupBytes(
    Uint8List blob,
    String password, {
    int iterations = pbkdf2Iterations,
  }) async {
    final minLen = magicBytes.length + saltBytes + nonceBytes + macBytes;
    if (blob.length < minLen) {
      throw const FormatException('Invalid backup file format.');
    }
    for (var i = 0; i < magicBytes.length; i++) {
      if (blob[i] != magicBytes[i]) {
        throw const FormatException('Invalid backup file format.');
      }
    }
    if (password.isEmpty) {
      throw ArgumentError('Backup password is required.');
    }
    var offset = magicBytes.length;
    final salt = blob.sublist(offset, offset + saltBytes);
    offset += saltBytes;
    final nonce = blob.sublist(offset, offset + nonceBytes);
    offset += nonceBytes;
    final cipherWithMac = blob.sublist(offset);
    final cipherText = cipherWithMac.sublist(0, cipherWithMac.length - macBytes);
    final mac = Mac(cipherWithMac.sublist(cipherWithMac.length - macBytes));

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations < 100000 ? 100000 : iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(password: password, nonce: salt);
    final aesGcm = AesGcm.with256bits();
    try {
      final plain = await aesGcm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: key,
        aad: magicBytes,
      );
      return Uint8List.fromList(plain);
    } catch (_) {
      throw const FormatException('Incorrect backup password or corrupted backup.');
    }
  }
}

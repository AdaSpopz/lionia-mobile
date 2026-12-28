import 'dart:convert';
import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

class UpdateInfo {
  final String version;
  final String downloadUrl;
  final String sha256;
  final String notes;

  const UpdateInfo({
    required this.version,
    required this.downloadUrl,
    required this.sha256,
    this.notes = '',
  });
}

class UpdaterService {
  static final RegExp _sha256Re = RegExp(r'^[0-9a-fA-F]{64}$');

  static List<int> parseVersion(String versionStr) {
    final clean = versionStr.trim().replaceFirst(RegExp(r'^[vV]'), '');
    if (clean.isEmpty) return [0];
    return clean.split('.').map((part) {
      final m = RegExp(r'^(\d+)').firstMatch(part.trim());
      return m != null ? int.parse(m.group(1)!) : 0;
    }).toList();
  }

  static bool isNewerVersion(String remote, String local) {
    final r = parseVersion(remote);
    final l = parseVersion(local);
    final maxLen = r.length > l.length ? r.length : l.length;
    for (var i = 0; i < maxLen; i++) {
      final rv = i < r.length ? r[i] : 0;
      final lv = i < l.length ? l[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }

  static UpdateInfo? parseManifest(
    String body, {
    required String currentVersion,
  }) {
    final data = jsonDecode(body);
    if (data is! Map<String, dynamic>) return null;
    final remoteVer = (data['version'] ?? '').toString().trim();
    final dlUrl = (data['download_url'] ?? '').toString().trim();
    final sha = (data['sha256'] ?? '').toString().trim().toLowerCase();
    final notes = (data['notes'] ?? '').toString().trim();
    if (remoteVer.isEmpty ||
        !dlUrl.startsWith('https://') ||
        !_sha256Re.hasMatch(sha)) {
      return null;
    }
    if (!isNewerVersion(remoteVer, currentVersion)) return null;
    return UpdateInfo(
      version: remoteVer,
      downloadUrl: dlUrl,
      sha256: sha,
      notes: notes,
    );
  }

  static Future<UpdateInfo?> checkUpdate({
    required String manifestUrl,
    required String currentVersion,
  }) async {
    if (!manifestUrl.startsWith('https://')) {
      throw ArgumentError('Update manifest must use HTTPS.');
    }
    final resp = await http
        .get(Uri.parse(manifestUrl), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) return null;
    return parseManifest(resp.body, currentVersion: currentVersion);
  }

  static Future<String> downloadAndVerifyApk(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    if (!info.downloadUrl.startsWith('https://')) {
      throw ArgumentError('Download URL must use HTTPS.');
    }
    if (!_sha256Re.hasMatch(info.sha256)) {
      throw ArgumentError('Invalid expected SHA-256.');
    }

    final dir = await getTemporaryDirectory();
    final safeVer = info.version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final file = File('${dir.path}/lionia-mobile-$safeVer.apk');
    if (await file.exists()) {
      await file.delete();
    }

    final client = http.Client();
    IOSink? fileSink;
    try {
      final request = http.Request('GET', Uri.parse(info.downloadUrl));
      final response = await client.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception('APK download failed (${response.statusCode})');
      }

      final totalBytes = response.contentLength ?? 0;
      var receivedBytes = 0;
      final hashSink = Sha256().newHashSink();
      fileSink = file.openWrite();

      await for (final chunk in response.stream) {
        fileSink.add(chunk);
        hashSink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          onProgress?.call((receivedBytes / totalBytes).clamp(0.0, 1.0));
        }
      }

      await fileSink.flush();
      await fileSink.close();
      fileSink = null;

      hashSink.close();
      final digest = await hashSink.hash();
      final actualHex = digest.bytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join()
          .toLowerCase();

      if (actualHex != info.sha256.toLowerCase()) {
        if (await file.exists()) await file.delete();
        throw Exception('SHA-256 mismatch: expected ${info.sha256}, got $actualHex');
      }

      return file.path;
    } catch (_) {
      if (fileSink != null) {
        await fileSink.close();
      }
      if (await file.exists()) {
        await file.delete();
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  static Future<void> installApk(String filePath) async {
    final result = await OpenFilex.open(
      filePath,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw Exception('Installer failed: ${result.message}');
    }
  }
}

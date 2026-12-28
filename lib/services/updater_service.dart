import 'dart:convert';
import 'package:http/http.dart' as http;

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

  static Future<UpdateInfo?> checkUpdate({
    required String manifestUrl,
    required String currentVersion,
  }) async {
    if (!manifestUrl.startsWith('https://')) {
      throw ArgumentError('Update manifest must use HTTPS.');
    }
    final resp = await http
        .get(Uri.parse(manifestUrl), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final remoteVer = (data['version'] ?? '').toString().trim();
    final dlUrl = (data['download_url'] ?? '').toString().trim();
    final sha = (data['sha256'] ?? '').toString().trim().toLowerCase();
    final notes = (data['notes'] ?? '').toString().trim();
    if (remoteVer.isEmpty || !dlUrl.startsWith('https://') || !_sha256Re.hasMatch(sha)) {
      return null;
    }
    if (!isNewerVersion(remoteVer, currentVersion)) return null;
    return UpdateInfo(version: remoteVer, downloadUrl: dlUrl, sha256: sha, notes: notes);
  }
}

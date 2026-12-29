import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lionia_mobile/config/app_config.dart';
import 'package:lionia_mobile/services/notification_service.dart';
import 'package:lionia_mobile/services/updater_service.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

class SettingsScreen extends StatefulWidget {
  final LioniaState state;
  const SettingsScreen({super.key, required this.state});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  Future<String?> _askPasswordDialog(String title) async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: InputDecoration(labelText: widget.state.strings.tr('backup_password')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(widget.state.strings.tr('cancel_btn')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: Text(widget.state.strings.tr('save_btn')),
          ),
        ],
      ),
    );
  }

  Future<void> _exportBackup() async {
    final s = widget.state.strings;
    final pass = await _askPasswordDialog(s.tr('export_backup_btn'));
    if (pass == null || pass.length < 4) return;
    setState(() => _busy = true);
    try {
      final bytes = await widget.state.exportBackupBytes(pass);
      final saved = await FilePicker.platform.saveFile(
        dialogTitle: s.tr('export_backup_btn'),
        fileName: 'lionia-backup.lionia-backup',
        bytes: bytes,
      );
      if (mounted && saved != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.tr('backup_exported'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    final s = widget.state.strings;
    final result = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    var bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null) return;

    final pass = await _askPasswordDialog(s.tr('import_backup_btn'));
    if (pass == null || pass.isEmpty) return;

    setState(() => _busy = true);
    try {
      final res = await widget.state.importBackupBytes(bytes, pass);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.tr('backup_imported', {
              'tasks': '${res.tasks}',
              'subs': '${res.subtasks}',
              'items': '${res.items}',
            })),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deductPointsDialog() async {
    final s = widget.state.strings;
    final ctrl = TextEditingController(text: '10');
    final val = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.tr('deduct_points_btn')),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: s.tr('deduct_reason')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.tr('cancel_btn')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(int.tryParse(ctrl.text.trim())),
            child: Text(s.tr('save_btn')),
          ),
        ],
      ),
    );
    if (val != null && val > 0) {
      widget.state.deductPoints(val);
    }
  }

  Future<void> _checkUpdates() async {
    final s = widget.state.strings;
    setState(() => _busy = true);
    try {
      final info = await UpdaterService.checkUpdate(
        manifestUrl: AppConfig.updateManifestUrl,
        currentVersion: AppConfig.appVersion,
      );
      if (!mounted) return;
      if (info == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.tr('up_to_date', {'ver': AppConfig.appVersion}))),
        );
      } else {
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(s.tr('update_available', {'ver': info.version})),
            content: Text(info.notes.isNotEmpty ? info.notes : info.downloadUrl),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.tr('cancel_btn')),
              ),
              FilledButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  setState(() => _busy = true);
                  try {
                    final path = await UpdaterService.downloadAndVerifyApk(info);
                    await UpdaterService.installApk(path);
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Update error: $e')),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _busy = false);
                  }
                },
                child: Text(s.tr('download_install_btn')),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final cfg = widget.state.settings;
    final p = LioniaPalette.of(cfg.theme);

    return Scaffold(
      appBar: AppBar(title: Text(s.tr('settings_header'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    value: cfg.language,
                    decoration: InputDecoration(labelText: s.tr('language_label')),
                    items: const [
                      DropdownMenuItem(value: 'pt_BR', child: Text('Português (PT-BR)')),
                      DropdownMenuItem(value: 'en_US', child: Text('English (ENG)')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        widget.state.updateSettings(cfg.copyWith(language: v));
                        setState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: cfg.theme,
                    decoration: InputDecoration(labelText: s.tr('theme_label')),
                    items: [
                      DropdownMenuItem(value: 'dark', child: Text(s.tr('theme_dark'))),
                      DropdownMenuItem(value: 'light', child: Text(s.tr('theme_light'))),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        widget.state.updateSettings(cfg.copyWith(theme: v));
                        setState(() {});
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.tr('notifications_section'), style: TextStyle(fontWeight: FontWeight.w700, color: p.gold)),
                  SwitchListTile(
                    value: cfg.notifyEnabled,
                    onChanged: (v) async {
                      if (v) {
                        final ok = await NotificationService.instance.requestPermission();
                        if (!ok && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.tr('notify_denied'))),
                          );
                          return;
                        }
                      }
                      widget.state.updateSettings(cfg.copyWith(notifyEnabled: v));
                      setState(() {});
                    },
                    title: Text(s.tr('notify_enable')),
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (cfg.notifyEnabled) ...[
                    DropdownButtonFormField<int>(
                      value: const [15, 30, 60, 120].contains(cfg.notifyIntervalMinutes)
                          ? cfg.notifyIntervalMinutes
                          : 60,
                      decoration: InputDecoration(labelText: s.tr('notify_interval')),
                      items: const [
                        DropdownMenuItem(value: 15, child: Text('15 min')),
                        DropdownMenuItem(value: 30, child: Text('30 min')),
                        DropdownMenuItem(value: 60, child: Text('60 min')),
                        DropdownMenuItem(value: 120, child: Text('120 min')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          widget.state.updateSettings(cfg.copyWith(notifyIntervalMinutes: v));
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final ok = await NotificationService.instance.requestPermission();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(ok ? s.tr('notify_granted') : s.tr('notify_denied')),
                                ),
                              );
                            }
                          },
                          child: Text(s.tr('notify_permission_btn')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            final ok = await NotificationService.instance.showNow(
                              id: 2001,
                              title: s.tr('notify_test_title'),
                              body: s.tr('notify_test_body'),
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(ok ? s.tr('notify_sent') : s.tr('notify_denied')),
                                ),
                              );
                            }
                          },
                          child: Text(s.tr('notify_test_btn')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: Text(s.tr('points_section'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${widget.state.pointsBalance} pts'),
              trailing: OutlinedButton(
                onPressed: _deductPointsDialog,
                child: Text(s.tr('deduct_points_btn')),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.tr('backup_section'), style: TextStyle(fontWeight: FontWeight.w700, color: p.gold)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _exportBackup,
                          icon: const Icon(Icons.upload_file),
                          label: Text(s.tr('export_backup_btn')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _importBackup,
                          icon: const Icon(Icons.download),
                          label: Text(s.tr('import_backup_btn')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.tr('cloud_section'), style: TextStyle(fontWeight: FontWeight.w700, color: p.gold)),
                  const SizedBox(height: 8),
                  if (widget.state.savedUsername.isNotEmpty || widget.state.displayName.isNotEmpty)
                    Text(
                      '@${widget.state.savedUsername.isNotEmpty ? widget.state.savedUsername : widget.state.displayName}',
                      style: TextStyle(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () async {
                                  String? pass;
                                  if (!widget.state.hasCipher) {
                                    pass = await _askPasswordDialog(s.tr('password'));
                                    if (pass == null || pass.length < 4) return;
                                  }
                                  try {
                                    await widget.state.syncNow(password: pass);
                                    if (context.mounted && widget.state.lastSyncMessage != null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(widget.state.lastSyncMessage!)),
                                      );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Sync error: $e')),
                                      );
                                    }
                                  }
                                },
                          icon: const Icon(Icons.sync),
                          label: Text(s.tr('sync_now')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _checkUpdates,
                          icon: const Icon(Icons.system_update),
                          label: Text(s.tr('check_updates_btn')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: p.danger),
                      onPressed: () async {
                        await widget.state.logout();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.logout),
                      label: Text(s.tr('logout_btn')),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              s.tr('version_label', {'ver': AppConfig.appVersion, 'env': AppConfig.envName}),
              style: TextStyle(color: p.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

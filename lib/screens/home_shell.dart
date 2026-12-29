import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lionia_mobile/config/app_config.dart';
import 'package:lionia_mobile/screens/dashboard_screen.dart';
import 'package:lionia_mobile/screens/focus_screen.dart';
import 'package:lionia_mobile/screens/schedule_screen.dart';
import 'package:lionia_mobile/screens/settings_screen.dart';
import 'package:lionia_mobile/screens/store_screen.dart';
import 'package:lionia_mobile/screens/tasks_screen.dart';
import 'package:lionia_mobile/services/notification_service.dart';
import 'package:lionia_mobile/services/updater_service.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

class HomeShell extends StatefulWidget {
  final LioniaState state;
  const HomeShell({super.key, required this.state});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  UpdateInfo? _update;
  bool _downloadingUpdate = false;
  double _downloadProgress = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_checkForUpdatesOnStartup());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(NotificationService.instance.requestPermission());
    });
  }

  Future<void> _checkForUpdatesOnStartup() async {
    try {
      final info = await UpdaterService.checkUpdate(
        manifestUrl: AppConfig.updateManifestUrl,
        currentVersion: AppConfig.appVersion,
      );
      if (mounted && info != null) {
        setState(() => _update = info);
      }
    } catch (_) {}
  }

  Future<void> _downloadAndInstallUpdate() async {
    final info = _update;
    if (info == null || _downloadingUpdate) return;
    setState(() {
      _downloadingUpdate = true;
      _downloadProgress = 0;
    });
    try {
      final path = await UpdaterService.downloadAndVerifyApk(
        info,
        onProgress: (p) {
          if (mounted) setState(() => _downloadProgress = p);
        },
      );
      await UpdaterService.installApk(path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingUpdate = false);
    }
  }

  Future<void> _syncNow() async {
    try {
      await widget.state.syncNow();
      if (mounted && widget.state.lastSyncMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.state.lastSyncMessage!)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync error: $e')),
        );
      }
    }
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(state: widget.state),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final p = LioniaPalette.of(widget.state.settings.theme);

    final pages = [
      TasksScreen(state: widget.state),
      DashboardScreen(state: widget.state),
      FocusScreen(state: widget.state),
      ScheduleScreen(state: widget.state),
      StoreScreen(state: widget.state),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(
              'LIONIA',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: p.gold,
                letterSpacing: 1.1,
              ),
            ),
            if (AppConfig.isHomolog) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: p.danger,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text(
                  'HOMOLOG',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: p.gold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.gold),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🪙', style: const TextStyle(fontSize: 13)),
                const SizedBox(width: 4),
                Text(
                  s.tr('points_badge', {'pts': '${widget.state.pointsBalance}'}),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: p.gold,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: s.tr('sync_now'),
            onPressed: widget.state.syncing ? null : _syncNow,
            icon: widget.state.syncing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: p.gold),
                  )
                : const Icon(Icons.sync),
          ),
          IconButton(
            tooltip: s.tr('nav_settings'),
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_update != null)
            Material(
              color: p.blue.withValues(alpha: 0.16),
              child: InkWell(
                onTap: _downloadingUpdate ? null : _downloadAndInstallUpdate,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.gold.withValues(alpha: 0.6))),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _downloadingUpdate
                                  ? s.tr('downloading_update')
                                  : s.tr('update_banner', {'ver': _update!.version}),
                              style: TextStyle(
                                color: p.gold,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (!_downloadingUpdate)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => setState(() => _update = null),
                            ),
                        ],
                      ),
                      if (_downloadingUpdate) ...[
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: _downloadProgress > 0 ? _downloadProgress : null,
                          color: p.gold,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.check_circle_outline),
            selectedIcon: const Icon(Icons.check_circle),
            label: s.tr('nav_tasks'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.bar_chart_outlined),
            selectedIcon: const Icon(Icons.bar_chart),
            label: s.tr('nav_dashboard'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.timer_outlined),
            selectedIcon: const Icon(Icons.timer),
            label: s.tr('nav_focus'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month),
            label: s.tr('nav_schedule'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.storefront_outlined),
            selectedIcon: const Icon(Icons.storefront),
            label: s.tr('nav_store'),
          ),
        ],
      ),
    );
  }
}

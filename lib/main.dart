import 'package:flutter/material.dart';
import 'package:lionia_mobile/config/app_config.dart';
import 'package:lionia_mobile/services/supabase_sync_service.dart';
import 'package:lionia_mobile/services/updater_service.dart';

void main() {
  runApp(const LioniaMobileApp());
}

class LioniaMobileApp extends StatelessWidget {
  const LioniaMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lionia',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B0D12),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFD4AF37),
          secondary: Color(0xFF2563EB),
          surface: Color(0xFF161C2C),
        ),
        useMaterial3: true,
      ),
      home: const LioniaHomePage(),
    );
  }
}

class LioniaHomePage extends StatefulWidget {
  const LioniaHomePage({super.key});

  @override
  State<LioniaHomePage> createState() => _LioniaHomePageState();
}

class _LioniaHomePageState extends State<LioniaHomePage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  List<SyncedTask> _tasks = [];
  UpdateInfo? _update;
  bool _loading = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _checkUpdates();
  }

  Future<void> _checkUpdates() async {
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

  Future<void> _syncNow() async {
    if (!AppConfig.isCloudConfigured) {
      setState(() => _statusMsg = 'Configure SUPABASE_URL e SUPABASE_ANON_KEY no build.');
      return;
    }
    setState(() {
      _loading = true;
      _statusMsg = null;
    });
    try {
      final svc = SupabaseSyncService(
        supabaseUrl: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
      );
      final session = await svc.signIn(_emailCtrl.text, _passCtrl.text);
      final cipher = await svc.getOrCreateCipher(session, _passCtrl.text);
      final pulled = await svc.pullTasks(session, cipher);
      if (mounted) {
        setState(() {
          _tasks = pulled;
          _statusMsg = 'Sincronizado: ${pulled.length} tarefa(s).';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _statusMsg = 'Erro: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('LIONIA', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFD4AF37))),
            if (AppConfig.isHomolog) ...[
              const SizedBox(width: 8),
              const Chip(
                label: Text('HOMOLOG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                backgroundColor: Color(0xFFDC2626),
              ),
            ],
          ],
        ),
        actions: [
          if (_update != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(label: Text('v${_update!.version}')),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    TextField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(labelText: 'E-mail Supabase'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Senha / Chave E2E'),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _loading ? null : _syncNow,
                        child: Text(_loading ? 'Sincronizando...' : 'Sincronizar com Nuvem'),
                      ),
                    ),
                    if (_statusMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(_statusMsg!, style: const TextStyle(fontSize: 12)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _tasks.isEmpty
                  ? const Center(child: Text('Nenhuma tarefa sincronizada ainda.'))
                  : ListView.builder(
                      itemCount: _tasks.length,
                      itemBuilder: (_, idx) {
                        final t = _tasks[idx];
                        return Card(
                          child: ListTile(
                            leading: Text(t.icon, style: const TextStyle(fontSize: 22)),
                            title: Text(t.title),
                            subtitle: Text('${t.frequency} • +${t.points} pts'
                                '${t.streakCount > 0 ? ' • 🔥 ${t.streakCount}' : ''}'),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

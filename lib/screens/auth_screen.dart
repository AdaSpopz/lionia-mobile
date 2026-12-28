import 'package:flutter/material.dart';
import 'package:lionia_mobile/config/app_config.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

class AuthScreen extends StatefulWidget {
  final LioniaState state;
  const AuthScreen({super.key, required this.state});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _userCtrl = TextEditingController();
  final _displayNameCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _rememberMe = true;
  bool _obscure = true;
  bool _loading = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() => _errorMsg = null);
    });
    _userCtrl.text = widget.state.savedUsername;
    _rememberMe = widget.state.rememberMe;
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _userCtrl.dispose();
    _displayNameCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = widget.state.strings;
    final username = _userCtrl.text.trim();
    final pass = _passCtrl.text;
    final isRegister = _tabCtrl.index == 1;

    if (username.length < 3) {
      setState(() => _errorMsg = s.tr('auth_invalid_username'));
      return;
    }
    if (pass.length < 4) {
      setState(() => _errorMsg = s.tr('auth_invalid_password'));
      return;
    }

    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      await widget.state.signInAndSync(
        username: username,
        password: pass,
        displayName: isRegister ? _displayNameCtrl.text.trim() : '',
        register: isRegister,
        rememberMe: isRegister ? true : _rememberMe,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final p = LioniaPalette.of(widget.state.settings.theme);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AnimatedBuilder(
                    animation: _tabCtrl,
                    builder: (_, __) {
                      final isRegister = _tabCtrl.index == 1;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'LIONIA',
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: p.gold,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              if (AppConfig.isHomolog) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: p.danger,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'HOMOLOG',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.tr('app_tagline'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textSecondary, fontSize: 13),
                          ),
                          const SizedBox(height: 18),
                          TabBar(
                            controller: _tabCtrl,
                            indicatorColor: p.gold,
                            labelColor: p.gold,
                            unselectedLabelColor: p.textSecondary,
                            tabs: [
                              Tab(text: s.tr('login_tab')),
                              Tab(text: s.tr('register_tab')),
                            ],
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _userCtrl,
                            autocorrect: false,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: s.tr('username'),
                              prefixIcon: const Icon(Icons.person_outline),
                            ),
                          ),
                          if (isRegister) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _displayNameCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: s.tr('display_name'),
                                prefixIcon: const Icon(Icons.badge_outlined),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: s.tr('password'),
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                            onSubmitted: (_) => _loading ? null : _submit(),
                          ),
                          if (!isRegister) ...[
                            const SizedBox(height: 8),
                            CheckboxListTile(
                              value: _rememberMe,
                              onChanged: _loading
                                  ? null
                                  : (v) => setState(() => _rememberMe = v ?? true),
                              title: Text(s.tr('remember_me'), style: const TextStyle(fontSize: 13)),
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                            ),
                          ] else
                            const SizedBox(height: 12),
                          if (_errorMsg != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: p.danger.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: p.danger.withValues(alpha: 0.5)),
                              ),
                              child: Text(
                                _errorMsg!,
                                style: TextStyle(color: p.danger, fontSize: 12),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: FilledButton(
                              onPressed: _loading ? null : _submit,
                              child: _loading
                                  ? Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: p.goldText,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(s.tr('syncing_cloud')),
                                      ],
                                    )
                                  : Text(
                                      isRegister
                                          ? s.tr('register_btn')
                                          : s.tr('login_btn'),
                                    ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

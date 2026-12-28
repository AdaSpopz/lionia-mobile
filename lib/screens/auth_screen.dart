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
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _rememberMe = true;
  bool _obscure = true;
  bool _loading = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _emailCtrl.text = widget.state.savedEmail;
    _rememberMe = widget.state.rememberMe;
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.length < 4) {
      setState(() => _errorMsg = 'E-mail e senha (mín. 4 caracteres) são obrigatórios.');
      return;
    }
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      await widget.state.signInAndSync(
        email: email,
        password: pass,
        register: _tabCtrl.index == 1,
        rememberMe: _rememberMe,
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
                  child: Column(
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
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: s.tr('email'),
                          prefixIcon: const Icon(Icons.email_outlined),
                        ),
                      ),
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
                      AnimatedBuilder(
                        animation: _tabCtrl,
                        builder: (_, __) => SizedBox(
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
                                    _tabCtrl.index == 0
                                        ? s.tr('login_btn')
                                        : s.tr('register_btn'),
                                  ),
                          ),
                        ),
                      ),
                    ],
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

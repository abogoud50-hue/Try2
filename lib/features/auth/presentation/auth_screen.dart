import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/router/app_router.dart';
import '../../../data/providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.startInLogin = false});

  final bool startInLogin;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  late bool _login = widget.startInLogin;
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  final _handle = TextEditingController();
  bool _busy = false;
  String? _msg;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _name.dispose();
    _handle.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.length < 6) {
      setState(() => _msg = 'أدخل بريداً صحيحاً وكلمة مرور (6 أحرف على الأقل)');
      return;
    }
    setState(() {
      _busy = true;
      _msg = null;
    });
    final auth = Supabase.instance.client.auth;
    try {
      if (_login) {
        await auth.signInWithPassword(email: email, password: pass);
      } else {
        final handle = _handle.text.trim().toLowerCase();
        if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(handle)) {
          setState(() => _msg = 'المعرّف: 3-20 حرفاً إنجليزياً أو أرقاماً أو _');
          return;
        }
        final name = _name.text.trim();
        final res = await auth.signUp(
          email: email,
          password: pass,
          data: {'name': name.isEmpty ? 'مستخدم' : name, 'handle': handle},
        );
        if (res.session == null) {
          setState(() {
            _login = true;
            _msg = 'تم إنشاء الحساب. فعّل بريدك ثم سجّل الدخول.';
          });
          return;
        }
      }
      ref.invalidate(currentUserProvider);
      if (mounted) context.go(AppRoutes.home);
    } on AuthException catch (e) {
      if (mounted) setState(() => _msg = e.message);
    } catch (_) {
      if (mounted) setState(() => _msg = 'حدث خطأ، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_login ? 'تسجيل الدخول' : 'إنشاء حساب')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (!_login) ...[
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'الاسم'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _handle,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                labelText: 'المعرّف (@)',
                hintText: 'username',
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _email,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pass,
            obscureText: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'كلمة المرور'),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_login ? 'دخول' : 'إنشاء الحساب'),
          ),
          if (_msg != null) ...[
            const SizedBox(height: 12),
            Text(_msg!, textAlign: TextAlign.center),
          ],
          TextButton(
            onPressed: _busy ? null : () => setState(() => _login = !_login),
            child: Text(_login ? 'ليس لدي حساب' : 'لدي حساب بالفعل'),
          ),
        ],
      ),
    );
  }
}

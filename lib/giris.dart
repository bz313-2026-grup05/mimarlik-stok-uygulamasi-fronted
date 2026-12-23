import 'dart:async';

import 'package:flutter/material.dart';

import 'state.dart';
import 'tema.dart';
import 'validators.dart';

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final _form = GlobalKey<FormState>();
  final email = TextEditingController(), pass = TextEditingController();
  bool hide = true;
  bool busy = false;
  bool rememberMe = false;
  String? err;

  Future<void> submit() async {
    if (busy) return;
    if (!_form.currentState!.validate())
      return; // e-posta biçimi hatalıysa istek atılmaz
    setState(() {
      busy = true;
      err = null;
    });
    final e = await st.login(
      email.text.trim().toLowerCase(),
      pass.text,
      rememberMe: rememberMe,
    );
    if (!mounted) return;
    setState(() {
      err = e;
      busy = false;
    });
  }

  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    final mesaj = err ?? st.error; // st.error: oturum süresi dolduysa
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: box(
                c,
                p: const EdgeInsets.all(28),
                Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFC8E65A),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.eco,
                          color: Color(0xFF1F4D3A),
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'MAK PEYZAJ',
                        style: Theme.of(c).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cs.primary,
                            ),
                      ),
                      const SizedBox(height: 4),
                      const Text('E-posta adresinle giriş yap.'),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: validateEmail,
                        decoration: const InputDecoration(
                          labelText: 'E-posta',
                          hintText: 'ad@firma.com',
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: pass,
                        obscureText: hide,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => submit(),
                        validator: (v) => validateRequired(v, 'Şifre'),
                        decoration: InputDecoration(
                          labelText: 'Şifre',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              hide ? Icons.visibility_off : Icons.visibility,
                            ),
                            onPressed: () => setState(() => hide = !hide),
                          ),
                        ),
                      ),
                      Material(
                        type: MaterialType.transparency,
                        child: CheckboxListTile(
                          value: rememberMe,
                          onChanged: (v) =>
                              setState(() => rememberMe = v ?? false),
                          title: const Text('Beni hatırla'),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                        ),
                      ),
                      if (mesaj != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(mesaj, style: TextStyle(color: cs.error)),
                        ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: submit,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                        ),
                        child: busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Giriş yap'),
                      ),
                      if (busy) const UyanmaNotu(),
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

/// Sunucu uykudaysa bekleme uzar; birkaç saniye sonra nedenini yazar.
class UyanmaNotu extends StatefulWidget {
  const UyanmaNotu({super.key});
  @override
  State<UyanmaNotu> createState() => _UyanmaNotuState();
}

class _UyanmaNotuState extends State<UyanmaNotu> {
  bool goster = false;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 5), () => setState(() => goster = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => goster
      ? const Padding(
          padding: EdgeInsets.only(top: 16),
          child: Text(
            'Sunucu uyanıyor. İlk açılış 2-3 dakika sürebilir, lütfen bekle.',
            textAlign: TextAlign.center,
          ),
        )
      : const SizedBox.shrink();
}

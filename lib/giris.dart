import 'package:flutter/material.dart';
import 'state.dart';
import 'tema.dart';

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final u = TextEditingController(), p = TextEditingController();
  bool hide = true;
  String? err;

  bool busy = false;

  Future<void> submit() async {
    if (busy) return;
    setState(() => busy = true);
    final e = await st.login(u.text, p.text);
    if (!mounted) return;
    setState(() {
      err = e;
      busy = false;
    });
  }

  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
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
                Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFFC8E65A), borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.eco, color: Color(0xFF1F4D3A), size: 30),
                  ),
                  const SizedBox(height: 20),
                  Text('MAK PEYZAJ', style: Theme.of(c).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
                  const SizedBox(height: 4),
                  const Text('Hesabınla giriş yap.'),
                  const SizedBox(height: 24),
                  TextField(controller: u, decoration: const InputDecoration(labelText: 'Kullanıcı adı', prefixIcon: Icon(Icons.person_outline))),
                  const SizedBox(height: 14),
                  TextField(
                    controller: p,
                    obscureText: hide,
                    onSubmitted: (_) => submit(),
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => hide = !hide)),
                    ),
                  ),
                  if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: TextStyle(color: cs.error))),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: submit, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Giriş yap')),
                  const SizedBox(height: 16),
                  const Text('Demo: admin / admin123  •  calisan / 1234', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

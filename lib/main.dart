import 'package:flutter/material.dart';

import 'state.dart';
import 'tema.dart';
import 'giris.dart';
import 'iskelet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  st.tryRestoreSession(); // "Beni hatırla" ile kaydedilmiş oturum varsa sessizce geri yüklenir
  runApp(const App());
}

class App extends StatelessWidget {
  // ignore: use_key_in_widget_constructors
  const App({super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: st,
    builder: (c, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      title: 'MAK PEYZAJ',
      themeMode: st.mode,
      theme: appTheme(false),
      darkTheme: appTheme(true),
      builder: (c, ch) => MediaQuery(
        data: MediaQuery.of(c)
            .copyWith(textScaler: TextScaler.linear(st.textScale)),
        child: ch!,
      ),
      home: st.restoring
          ? const _Splash()
          : st.user != null
              ? const Shell()
              : (st.restoreError != null ? const _TekrarDene() : const Login()),
    ),
  );
}

/// Kaydedilmiş oturum var ama sunucuya ulaşılamadı.
class _TekrarDene extends StatelessWidget {
  const _TekrarDene();
  @override
  Widget build(BuildContext c) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: 16),
                Text(st.restoreError ?? '', textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: st.tryRestoreSession,
                  child: const Text('Tekrar dene'),
                ),
                TextButton(
                  onPressed: st.skipRestore,
                  child: const Text('Giriş yap'),
                ),
              ],
            ),
          ),
        ),
      );
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext c) =>
      const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [CircularProgressIndicator(), UyanmaNotu()],
            ),
          ),
        ),
      );
}

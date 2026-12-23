import 'package:flutter/material.dart';

import 'state.dart';
import 'tema.dart';
import 'giris.dart';
import 'iskelet.dart';

void main() {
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
              : (st.user == null ? const Login() : const Shell()),
        ),
      );
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext c) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

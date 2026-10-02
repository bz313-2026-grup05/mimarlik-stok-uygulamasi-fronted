import 'package:flutter/material.dart';
import 'state.dart';
import 'tema.dart';
import 'giris.dart';
import 'iskelet.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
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
          builder: (c, ch) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(st.textScale)), child: ch!),
          home: st.user == null ? const Login() : const Shell(),
        ),
      );
}

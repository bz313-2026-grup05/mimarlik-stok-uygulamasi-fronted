import 'package:flutter/material.dart';

ThemeData appTheme(bool d) {
  final b = d ? Brightness.dark : Brightness.light;
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF1F4D3A),
      brightness: b,
    ).copyWith(
      primary: d ? const Color(0xFFA8D45A) : const Color(0xFF1F4D3A),
      onPrimary: d ? const Color(0xFF10201A) : Colors.white,
      surface: d ? const Color(0xFF1B2822) : Colors.white,
    ),
    scaffoldBackgroundColor:
        d ? const Color(0xFF111A16) : const Color(0xFFF1F3EE),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

Widget box(
  BuildContext c,
  Widget ch, {
  EdgeInsets p = const EdgeInsets.all(16),
}) =>
    Container(
      padding: p,
      decoration: BoxDecoration(
        color: Theme.of(c).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: Theme.of(c).dividerColor.withValues(alpha: .3)),
      ),
      child: ch,
    );

void snack(BuildContext c, String m) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(content: Text(m), behavior: SnackBarBehavior.floating),
  );

// Henüz doldurulmamış sayfalar için ortak boş sayfa
class BosSayfa extends StatelessWidget {
  final String baslik;
  final IconData ikon;
  const BosSayfa(this.baslik, this.ikon, {super.key});
  @override
  Widget build(BuildContext c) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 56, color: Theme.of(c).colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              baslik,
              style: Theme.of(c)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text('Bu sayfa daha sonra doldurulacak.'),
          ],
        ),
      );
}

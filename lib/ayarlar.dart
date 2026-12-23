import 'package:flutter/material.dart';

import 'state.dart';
import 'tema.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext ctx) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _baslik(BuildContext c, String t, IconData i) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Icon(i, size: 20, color: Theme.of(c).colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              t,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: Theme.of(c).colorScheme.primary,
              ),
            ),
          ],
        ),
      );

  Widget _icerik(BuildContext c) {
    return LayoutBuilder(
      builder: (c, k) {
        final w = k.maxWidth - 40;
        final cols = w >= 700 ? 2 : 1; // geniş ekranda 2 sütun
        final cw = (w - (cols - 1) * 12) / cols;
        Widget kart(Widget ch) => SizedBox(width: cw, child: box(c, ch));

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Ayarlar',
              style: Theme.of(c)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                kart(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _baslik(c, 'Hesap', Icons.person_outline),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.account_circle_outlined,
                          size: 36,
                        ),
                        title: Text(st.user!.name),
                        subtitle: Text(
                          st.isAdmin ? 'Yönetici hesabı' : 'Çalışan hesabı',
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        icon: const Icon(Icons.logout),
                        label: const Text('Çıkış yap'),
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: c,
                            builder: (d) => AlertDialog(
                              title: const Text('Çıkış yap'),
                              content: const Text(
                                'Hesabından çıkış yapılsın mı?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(d, false),
                                  child: const Text('Vazgeç'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(d, true),
                                  child: const Text('Çıkış yap'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) st.logout();
                        },
                      ),
                    ],
                  ),
                ),
                kart(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _baslik(c, 'Görünüm', Icons.palette_outlined),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Koyu tema'),
                        subtitle: const Text('Göz yormayan koyu görünüm'),
                        value: st.mode == ThemeMode.dark,
                        onChanged: st.setTheme,
                      ),
                      const Divider(),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text('Yazı boyutu'),
                      ),
                      SegmentedButton<double>(
                        segments: const [
                          ButtonSegment(value: 0.9, label: Text('Küçük')),
                          ButtonSegment(value: 1.0, label: Text('Normal')),
                          ButtonSegment(value: 1.15, label: Text('Büyük')),
                        ],
                        selected: {st.textScale},
                        onSelectionChanged: (v) => st.setTextScale(v.first),
                      ),
                    ],
                  ),
                ),
                kart(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _baslik(c, 'Bildirimler', Icons.notifications_none),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Kritik stok rozeti'),
                        subtitle: const Text(
                          'Zil simgesinde kritik ürün sayısını göster',
                        ),
                        value: st.badge,
                        onChanged: st.setBadge,
                      ),
                    ],
                  ),
                ),
                if (st.isAdmin)
                  kart(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _baslik(c, 'Stok', Icons.inventory_2_outlined),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Varsayılan kritik seviye'),
                          subtitle: const Text(
                            'Yeni ürünlerde başlangıç değeri',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () =>
                                    st.setDefaultMin(st.defaultMin - 1),
                              ),
                              Text(
                                '${st.defaultMin}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () =>
                                    st.setDefaultMin(st.defaultMin + 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

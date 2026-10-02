import 'package:flutter/material.dart';
import 'models.dart';
import 'state.dart';
import 'tema.dart';

class Alerts extends StatelessWidget {
  const Alerts({super.key});
  @override
  Widget build(BuildContext c) {
    final l = st.low;
    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(20), shrinkWrap: true, children: [
        Text('Kritik stok uyarıları', style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (l.isEmpty) const Text('Kritik seviyede ürün yok.'),
        for (final p in l)
          ListTile(
            leading: const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            title: Text(p.name),
            subtitle: Text('${p.qty} adet kaldı (alt limit ${p.min})'),
            onTap: () {
              Navigator.pop(c);
              st.go('stock', cat: p.cat);
            },
          ),
      ]),
    );
  }
}

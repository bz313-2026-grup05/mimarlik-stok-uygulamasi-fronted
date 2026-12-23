import 'package:flutter/material.dart';
import 'dart:math';
import 'bildirimler.dart';
import 'models.dart';
import 'state.dart';
import 'tema.dart';

class Donut extends CustomPainter {
  final List<double> v;
  Donut(this.v);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(13, 13, s.width - 26, s.height - 26);
    final t = v.fold(0.0, (a, b) => a + b);
    var a = -pi / 2;
    for (var i = 0; i < v.length; i++) {
      final sw = t == 0 ? 0.0 : 2 * pi * v[i] / t;
      c.drawArc(
          r,
          a,
          sw,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 26
            ..color = catColor(i));
      a += sw;
    }
  }

  @override
  bool shouldRepaint(_) => true;
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext ctx) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _icerik(BuildContext c) {
    if (!st.isAdmin) return const WorkerHome();
    final cs = Theme.of(c).colorScheme;
    final cats = st.cats;
    final sums = [for (final k in cats) st.catSum(k)];
    final tot = st.total;
    final top =
        sums.isEmpty ? -1 : sums.indexOf(sums.reduce(max)); // kategori yoksa -1
    final now = DateTime.now();
    const ay = [
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık'
    ];
    return LayoutBuilder(builder: (c, k) {
      final dar = k.maxWidth < 640;
      Widget stat(String t, String v, String s, IconData ic,
              {Color? sc, VoidCallback? onTap}) =>
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: box(
                  c,
                  p: EdgeInsets.all(dar ? 12 : 16),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(t,
                                      style: const TextStyle(fontSize: 13)))),
                          const SizedBox(width: 4),
                          Icon(ic, size: dar ? 18 : 24, color: cs.primary)
                        ]),
                        const SizedBox(height: 10),
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(v,
                                style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700))),
                        Text(s, style: TextStyle(fontSize: 12, color: sc)),
                      ])),
            ),
          );
      return RefreshIndicator(
        onRefresh: st.refresh,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(20), children: [
        Text('${now.day} ${ay[now.month - 1]} ${now.year}',
            style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Text('Merhaba, ${st.user!.name}.',
            style: Theme.of(c)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
        const SizedBox(height: 4),
        const Text('Stok durumunuz ve bugünün önemli detayları burada.'),
        const SizedBox(height: 16),
        IntrinsicHeight(
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
          stat('Toplam Ürün', '$tot', '${st.activeProductCount} çeşit kayıtlı',
              Icons.inventory_2_outlined,
              onTap: () => st.go('stock')),
          const SizedBox(width: 12),
          stat('Kategori', '${cats.length}', 'Aktif kategori',
              Icons.category_outlined),
          const SizedBox(width: 12),
          stat('Kritik Stok', '${st.criticalStockCount}',
              st.criticalStockCount > 0 ? 'Hemen kontrol edin' : 'Sorun yok',
              Icons.warning_amber_rounded,
              sc: st.criticalStockCount > 0 ? Colors.redAccent : null,
              onTap: () => bildirimleriAc(c)),
        ])),
        const SizedBox(height: 16),
        box(
          c,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(
                  child: Text('Stok Dağılımı',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700))),
              PopupMenuButton<String>(
                onSelected: (v) => st.go(v),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'stock', child: Text('Stokları aç')),
                  if (st.isAdmin)
                    const PopupMenuItem(
                        value: 'maintenance', child: Text('Bakımı aç')),
                ],
              ),
            ]),
            const Text('Kategorilere göre ürün yoğunluğu',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 16),
            Wrap(
                spacing: 24,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                children: [
                  SizedBox(
                    width: 180,
                    height: 180,
                    child: CustomPaint(
                      painter: Donut([for (final s in sums) s.toDouble()]),
                      child: Center(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('$tot',
                            style: const TextStyle(
                                fontSize: 26, fontWeight: FontWeight.w800)),
                        const Text('TOPLAM ÜRÜN',
                            style: TextStyle(fontSize: 9)),
                      ])),
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: Column(children: [
                      for (var i = 0; i < cats.length; i++)
                        InkWell(
                          onTap: () => st.go('stock', cat: cats[i]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(children: [
                              CircleAvatar(
                                  radius: 5, backgroundColor: catColor(i)),
                              const SizedBox(width: 10),
                              Expanded(child: Text(cats[i])),
                              Text(
                                  '%${tot == 0 ? 0 : (sums[i] * 100 / tot).round()}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                ]),
            if (top >= 0) const SizedBox(height: 16),
            if (top >= 0)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => st.go('stock', cat: cats[top]),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: catColor(1).withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    const Icon(Icons.trending_up),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            'En yoğun kategori: ${cats[top]}\nToplam stoğun %${tot == 0 ? 0 : (sums[top] * 100 / tot).round()}\'i oluşturuyor.')),
                    const Icon(Icons.arrow_forward),
                  ]),
                ),
              ),
          ]),
        ),
        ]),
      );
    });
  }
}

// ---------- ÇALIŞAN ANA SAYFASI ----------
class WorkerHome extends StatelessWidget {
  const WorkerHome({super.key});

  @override
  Widget build(BuildContext ctx) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _icerik(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    final low = st.low;
    final cats = st.cats;
    return LayoutBuilder(builder: (c, k) {
      final w = k.maxWidth - 40;
      final cw = w >= 600 ? (w - 12) / 2 : w;
      return RefreshIndicator(
        onRefresh: st.refresh,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(20), children: [
        Text('Merhaba, ${st.user!.name}.',
            style: Theme.of(c)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
        const SizedBox(height: 4),
        const Text('Bugün stokta dikkat etmen gerekenler burada.'),
        const SizedBox(height: 16),
        Wrap(spacing: 12, runSpacing: 12, children: [
          SizedBox(
            width: cw,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => st.go('stock'),
              child: box(
                  c,
                  Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          const Text('Toplam Ürün',
                              style: TextStyle(fontSize: 13)),
                          const SizedBox(height: 8),
                          Text('${st.total}',
                              style: const TextStyle(
                                  fontSize: 30, fontWeight: FontWeight.w700)),
                          Text('${st.activeProductCount} çeşit',
                              style: const TextStyle(fontSize: 12)),
                        ])),
                    Icon(Icons.inventory_2_outlined, color: cs.primary),
                  ])),
            ),
          ),
          SizedBox(
            width: cw,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => bildirimleriAc(c),
              child: box(
                  c,
                  Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          const Text('Kritik Stok',
                              style: TextStyle(fontSize: 13)),
                          const SizedBox(height: 8),
                          Text('${st.criticalStockCount}',
                              style: const TextStyle(
                                  fontSize: 30, fontWeight: FontWeight.w700)),
                          Text(
                              st.criticalStockCount > 0
                                  ? 'Hemen kontrol edin'
                                  : 'Sorun yok',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: st.criticalStockCount > 0
                                      ? Colors.redAccent
                                      : null)),
                        ])),
                    const Icon(Icons.warning_amber_rounded,
                        color: Colors.redAccent),
                  ])),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        box(
            c,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Kategoriler',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < cats.length; i++)
                  ActionChip(
                    avatar:
                        Icon(catIcon(cats[i]), size: 18, color: catColor(i)),
                    label: Text('${cats[i]} • ${st.catSum(cats[i])}'),
                    onPressed: () => st.go('stock', cat: cats[i]),
                  ),
              ]),
            ])),
        const SizedBox(height: 16),
        box(
            c,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Kritik ürünler',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              if (low.isEmpty)
                const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Kritik seviyede ürün yok.')),
              for (final p in low)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.warning_amber_rounded,
                      color: Colors.redAccent),
                  title: Text(p.name),
                  subtitle: Text(p.cat),
                  trailing: Text('${p.qty} / ${p.min}',
                      style: const TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w700)),
                  onTap: () => st.go('stock', cat: p.cat),
                ),
            ])),
        ]),
      );
    });
  }
}

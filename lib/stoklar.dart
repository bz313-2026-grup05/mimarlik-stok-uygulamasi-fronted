import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'state.dart';
import 'tema.dart';

class StockPage extends StatefulWidget {
  const StockPage({super.key});
  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  String ara = '';

  // ---- Kategori ekleme (admin) ----
  Future<void> kategoriDialog(BuildContext c) async {
    final ad = TextEditingController();
    var busy = false;
    String? err;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(builder: (d, set) {
        Future<void> kaydet() async {
          if (busy) return;
          set(() {
            busy = true;
            err = null;
          });
          final e = await st.addCategory(ad.text);
          if (!d.mounted) return;
          if (e == null) {
            Navigator.pop(d, true);
            return;
          }
          set(() {
            busy = false;
            err = e;
          });
        }

        return AlertDialog(
          title: const Text('Kategori ekle'),
          content: TextField(
            controller: ad,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: 'Kategori adı', errorText: err),
            onSubmitted: (_) => kaydet(),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(d, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: busy ? null : kaydet, child: const Text('Ekle')),
          ],
        );
      }),
    );
    if (ok == true && c.mounted) snack(c, '${ad.text.trim()} kategorisi eklendi.');
  }

  // ---- Ürün ekleme / düzenleme (admin). p null ise yeni ürün. ----
  Future<void> urunDialog(BuildContext c, [Product? p]) async {
    if (st.cats.isEmpty) {
      snack(c, 'Önce bir kategori ekle.');
      return;
    }
    final ad = TextEditingController(text: p?.name);
    final adet = TextEditingController(text: '${p?.qty ?? 0}');
    final alt = TextEditingController(text: '${p?.min ?? st.defaultMin}');
    final ilk = p?.cat ?? st.filter;
    String? cat = st.cats.contains(ilk) ? ilk : (p == null ? st.cats.first : null);
    var busy = false;
    String? err;

    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(builder: (d, set) {
        Future<void> kaydet() async {
          final q = int.tryParse(adet.text), m = int.tryParse(alt.text);
          if (ad.text.trim().isEmpty || cat == null || q == null || m == null) {
            set(() => err = 'Tüm alanları doldur.');
            return;
          }
          set(() {
            busy = true;
            err = null;
          });
          final yeni = Product(p?.id ?? '', ad.text.trim(), cat!, q, m);
          final oldu = p == null ? await st.add(yeni) : await st.edit(yeni);
          if (!d.mounted) return;
          if (oldu) {
            Navigator.pop(d, true);
            return;
          }
          set(() {
            busy = false;
            err = st.error ?? 'Kaydedilemedi.';
          });
        }

        Widget sayi(TextEditingController t, String etiket) => Expanded(
              child: TextField(
                controller: t,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                decoration: InputDecoration(labelText: etiket),
              ),
            );

        return AlertDialog(
          title: Text(p == null ? 'Ürün ekle' : 'Ürünü düzenle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 8),
              TextField(controller: ad, decoration: const InputDecoration(labelText: 'Ürün adı')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: cat,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: [for (final k in st.cats) DropdownMenuItem(value: k, child: Text(k, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => set(() => cat = v),
              ),
              const SizedBox(height: 12),
              Row(children: [sayi(adet, 'Adet'), const SizedBox(width: 12), sayi(alt, 'Kritik seviye')]),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: TextStyle(color: Theme.of(d).colorScheme.error))),
            ]),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(d, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: busy ? null : kaydet, child: const Text('Kaydet')),
          ],
        );
      }),
    );
    if (ok == true && c.mounted) snack(c, p == null ? 'Ürün eklendi.' : 'Ürün güncellendi.');
  }

  // ---- Hasar / fire bildirimi (admin ve çalışan) ----
  Future<void> hasarDialog(BuildContext c, Product p) async {
    final adet = TextEditingController(text: '1');
    final aciklama = TextEditingController();
    var busy = false;
    String? err;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(builder: (d, set) {
        Future<void> gonder() async {
          final q = int.tryParse(adet.text);
          if (q == null || q <= 0) {
            set(() => err = 'Geçerli bir miktar gir.');
            return;
          }
          set(() {
            busy = true;
            err = null;
          });
          final e = await st.reportDamage(p, q, aciklama.text);
          if (!d.mounted) return;
          if (e == null) {
            Navigator.pop(d, true);
            return;
          }
          set(() {
            busy = false;
            err = e;
          });
        }

        return AlertDialog(
          title: Text('${p.name} - Hasar/fire bildir'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: adet,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                decoration: const InputDecoration(labelText: 'Miktar'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: aciklama,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Açıklama (opsiyonel)'),
              ),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: TextStyle(color: Theme.of(d).colorScheme.error))),
            ]),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(d, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: busy ? null : gonder, child: const Text('Bildir')),
          ],
        );
      }),
    );
    if (ok == true && c.mounted) snack(c, 'Hasar/fire bildirimi kaydedildi.');
  }

  // ---- Stok hareket geçmişi ----
  Future<void> gecmisGoster(BuildContext c, Product p) async {
    List<StockMovement>? hareketler;
    String? hata;
    try {
      hareketler = await st.movements(p);
    } catch (e) {
      hata = '$e';
    }
    if (!c.mounted) return;
    await showModalBottomSheet(
      context: c,
      builder: (d) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          shrinkWrap: true,
          children: [
            Text('${p.name} - Hareket geçmişi', style: Theme.of(d).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (hata != null) Text(hata, style: TextStyle(color: Theme.of(d).colorScheme.error)),
            if (hareketler != null && hareketler.isEmpty) const Text('Henüz hareket kaydı yok.'),
            if (hareketler != null)
              for (final h in hareketler)
                ListTile(
                  leading: Icon(
                    switch (h.type) { 'IN' => Icons.add_circle_outline, 'OUT' => Icons.remove_circle_outline, _ => Icons.sync_alt },
                    color: switch (h.type) { 'IN' => Colors.green, 'OUT' => Colors.redAccent, _ => null },
                  ),
                  title: Text('${h.typeLabel} • ${h.quantity}'),
                  subtitle: Text(
                      '${h.date.day.toString().padLeft(2, '0')}.${h.date.month.toString().padLeft(2, '0')}.${h.date.year} ${h.date.hour.toString().padLeft(2, '0')}:${h.date.minute.toString().padLeft(2, '0')}'
                      '${h.description == null || h.description!.isEmpty ? '' : '\n${h.description}'}'),
                  isThreeLine: h.description != null && h.description!.isNotEmpty,
                ),
          ],
        ),
      ),
    );
  }

  Future<void> sil(BuildContext c, Product p) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Ürünü sil'),
        content: Text('${p.name} silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok == true && await st.remove(p) && c.mounted) snack(c, 'Ürün silindi.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _kategoriler(BuildContext c) => Wrap(spacing: 8, runSpacing: 8, children: [
        // En baştaki buton: kategori ekle (sadece admin görür)
        if (st.isAdmin)
          ActionChip(
            avatar: const Icon(Icons.add, size: 18),
            label: const Text('Kategori ekle'),
            onPressed: () => kategoriDialog(c),
          ),
        ChoiceChip(label: const Text('Tümü'), selected: st.filter == null, onSelected: (_) => st.go('stock')),
        for (final k in st.cats) ChoiceChip(label: Text(k), selected: st.filter == k, onSelected: (_) => st.go('stock', cat: k)),
      ]);

  Widget _urun(BuildContext c, Product p) {
    final renk = catColor(st.catIndex(p.cat));
    return box(
      c,
      p: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      Row(children: [
        CircleAvatar(backgroundColor: renk.withValues(alpha: .18), child: Icon(catIcon(p.cat), color: renk)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(p.cat, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
            if (p.low) Text('Kritik (alt limit ${p.min})', style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
          ]),
        ),
        IconButton(tooltip: 'Azalt', icon: const Icon(Icons.remove_circle_outline), onPressed: p.qty == 0 ? null : () => st.setQty(p, p.qty - 1)),
        Text('${p.qty}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.low ? Colors.redAccent : null)),
        IconButton(tooltip: 'Artır', icon: const Icon(Icons.add_circle_outline), onPressed: () => st.setQty(p, p.qty + 1)),
        PopupMenuButton<String>(
          onSelected: (v) => switch (v) {
            'e' => urunDialog(c, p),
            'd' => sil(c, p),
            'h' => hasarDialog(c, p),
            _ => gecmisGoster(c, p), // 'g'
          },
          itemBuilder: (_) => [
            if (st.isAdmin) const PopupMenuItem(value: 'e', child: Text('Düzenle')),
            if (st.isAdmin) const PopupMenuItem(value: 'd', child: Text('Sil')),
            const PopupMenuItem(value: 'h', child: Text('Hasar/fire bildir')),
            const PopupMenuItem(value: 'g', child: Text('Hareket geçmişi')),
          ],
        ),
      ]),
    );
  }

  Widget _icerik(BuildContext c) {
    final q = kucukHarf(ara.trim());
    final l = st.items.where((p) => (st.filter == null || p.cat == st.filter) && kucukHarf(p.name).contains(q)).toList();
    return Stack(children: [
      LayoutBuilder(builder: (c, k) {
        final cols = k.maxWidth >= 800 ? 2 : 1;
        final cw = (k.maxWidth - 40 - (cols - 1) * 12) / cols;
        return RefreshIndicator(
          onRefresh: st.refresh,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 12, 20, 96), children: [
            Text('Stoklar', style: Theme.of(c).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(hintText: 'Ürün ara', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => ara = v),
            ),
            const SizedBox(height: 12),
            _kategoriler(c),
            const SizedBox(height: 16),
            if (l.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(child: st.loading ? const CircularProgressIndicator() : const Text('Gösterilecek ürün yok.')),
              ),
            Wrap(spacing: 12, runSpacing: 12, children: [for (final p in l) SizedBox(width: cw, child: _urun(c, p))]),
          ]),
        );
      }),
      if (st.isAdmin)
        Positioned(
          right: 20,
          bottom: 20,
          child: FloatingActionButton.extended(onPressed: () => urunDialog(c), icon: const Icon(Icons.add), label: const Text('Ürün ekle')),
        ),
    ]);
  }
}

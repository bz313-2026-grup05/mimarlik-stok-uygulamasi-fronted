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

  // ---- Kategori ekleme / yeniden adlandırma (admin). [eski] null ise yeni kategori. ----
  Future<void> kategoriDialog(BuildContext c, [String? eski]) async {
    final ad = TextEditingController(text: eski);
    var busy = false;
    String? err;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Future<void> kaydet() async {
            if (busy) return;
            set(() {
              busy = true;
              err = null;
            });
            final e = eski == null
                ? await st.addCategory(ad.text)
                : await st.renameCategory(eski, ad.text);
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
            title: Text(
                eski == null ? 'Kategori ekle' : 'Kategoriyi yeniden adlandır'),
            content: TextField(
              controller: ad,
              autofocus: true,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Kategori adı',
                errorText: err,
              ),
              onSubmitted: (_) => kaydet(),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(d, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: busy ? null : kaydet,
                child: Text(eski == null ? 'Ekle' : 'Kaydet'),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && c.mounted)
      snack(
          c,
          eski == null
              ? '${ad.text.trim()} kategorisi eklendi.'
              : 'Kategori adı güncellendi.');
  }

  Future<void> kategoriSil(BuildContext c, String ad) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Kategoriyi sil'),
        content: Text('$ad kategorisi silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final e = await st.deleteCategory(ad);
    if (c.mounted) snack(c, e ?? '$ad kategorisi silindi.');
  }

  /// Listenin yenilenmesi sonrası ürünün güncel hali.
  Product _guncel(Product p) =>
      st.items.where((x) => x.id == p.id).firstOrNull ?? p;

  // ---- Ürün adedini doğrudan düzenleme ----
  Future<void> adetDialog(BuildContext c, Product ilk) async {
    var p = ilk;
    final adet = TextEditingController(text: '${p.qty}');
    var azalt = false; // false: yeni adet girilir, true: düşülecek adet girilir
    var busy = false;
    String? err;

    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Future<void> kaydet() async {
            final q = int.tryParse(adet.text.trim());
            if (q == null || q < 0) {
              set(() => err = '0 veya daha büyük bir sayı gir.');
              return;
            }
            if (azalt && q == 0) {
              set(() => err = 'Azaltılacak adedi gir.');
              return;
            }
            if (azalt && q > p.qty) {
              set(() => err = 'Stokta yalnızca ${p.qty} adet var.');
              return;
            }
            set(() {
              busy = true;
              err = null;
            });
            final e =
                azalt ? await st.decreaseQty(p, q) : await st.setQty(p, q);
            if (!d.mounted) return;
            if (e != null) {
              set(() {
                busy = false;
                err = e;
                p = _guncel(p);
              });
              return;
            }
            Navigator.pop(d, true);
          }

          final dusulecek = int.tryParse(adet.text) ?? 0;
          return AlertDialog(
            title: const Text('Adedi güncelle'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  softWrap: true,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Yeni adet')),
                    ButtonSegment(value: true, label: Text('Azalt')),
                  ],
                  selected: {azalt},
                  onSelectionChanged: busy
                      ? null
                      : (s) => set(() {
                          azalt = s.first;
                          err = null;
                          adet.text = azalt ? '' : '${p.qty}';
                        }),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: adet,
                  autofocus: true,
                  onChanged: (_) => set(() => err = null),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(7),
                  ],
                  decoration: InputDecoration(
                    labelText: azalt ? 'Azaltılacak adet' : 'Yeni adet',
                    errorMaxLines: 4,
                    helperText: !azalt
                        ? 'Mevcut: ${p.qty}'
                        : dusulecek > 0 && dusulecek <= p.qty
                            ? 'Kalan: ${p.qty - dusulecek}'
                            : 'Mevcut: ${p.qty}',
                    errorText: err,
                  ),
                  onSubmitted: (_) => kaydet(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(d, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: busy ? null : kaydet,
                child: const Text('Kaydet'),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && c.mounted) {
      snack(c, '${p.name} adedi güncellendi.');
    }
  }

  // ---- Ürün ekleme / düzenleme (admin). p null ise yeni ürün. ----
  Future<void> urunDialog(BuildContext c, [Product? ilkHali]) async {
    var p = ilkHali;
    if (st.cats.isEmpty) {
      snack(c, 'Önce bir kategori ekle.');
      return;
    }
    final ad = TextEditingController(text: p?.name);
    final adet = TextEditingController(text: '${p?.qty ?? 0}');
    final alt = TextEditingController(text: '${p?.min ?? st.defaultMin}');
    final ilk = p?.cat ?? st.filter;
    String? cat =
        st.cats.contains(ilk) ? ilk : (p == null ? st.cats.first : null);
    var busy = false;
    String? err;

    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Future<void> kaydet() async {
            final q = int.tryParse(adet.text), m = int.tryParse(alt.text);
            if (ad.text.trim().isEmpty ||
                cat == null ||
                q == null ||
                m == null) {
              set(() => err = 'Tüm alanları doldur.');
              return;
            }
            set(() {
              busy = true;
              err = null;
            });
            final yeni = Product(p?.id ?? '', ad.text.trim(), cat!, q, m);
            final eski = p;
            final String? e;
            if (eski == null) {
              e = await st.add(yeni) ? null : (st.error ?? 'Kaydedilemedi.');
            } else {
              e = await st.edit(yeni, seenQty: eski.qty);
            }
            if (!d.mounted) return;
            if (e == null) {
              Navigator.pop(d, true);
              return;
            }
            set(() {
              busy = false;
              err = e;
              if (eski != null) {
                // Adede dokunulmadıysa alan da güncel adedi göstersin; yoksa eski adet geri yazılırdı.
                final yeniHali = _guncel(eski);
                if (q == eski.qty) adet.text = '${yeniHali.qty}';
                p = yeniHali;
              }
            });
          }

          Widget sayi(TextEditingController t, String etiket) => Expanded(
                child: TextField(
                  controller: t,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(7),
                  ],
                  decoration: InputDecoration(labelText: etiket),
                ),
              );

          return AlertDialog(
            title: Text(p == null ? 'Ürün ekle' : 'Ürünü düzenle'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  TextField(
                    controller: ad,
                    decoration: const InputDecoration(labelText: 'Ürün adı'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: cat,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: [
                      for (final k in st.cats)
                        DropdownMenuItem(
                          value: k,
                          child: Text(k, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => set(() => cat = v),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      sayi(adet, 'Adet'),
                      const SizedBox(width: 12),
                      sayi(alt, 'Kritik seviye'),
                    ],
                  ),
                  if (err != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        err!,
                        style: TextStyle(color: Theme.of(d).colorScheme.error),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(d, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: busy ? null : kaydet,
                child: const Text('Kaydet'),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && c.mounted)
      snack(c, p == null ? 'Ürün eklendi.' : 'Ürün güncellendi.');
  }

  // ---- Hasar / fire bildirimi (admin ve çalışan) ----
  Future<void> hasarDialog(BuildContext c, Product p) async {
    final adet = TextEditingController(text: '1');
    final aciklama = TextEditingController();
    var busy = false;
    String? err;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: adet,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(7),
                    ],
                    decoration: const InputDecoration(labelText: 'Miktar'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: aciklama,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Açıklama (opsiyonel)',
                    ),
                  ),
                  if (err != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        err!,
                        style: TextStyle(color: Theme.of(d).colorScheme.error),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(d, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: busy ? null : gonder,
                child: const Text('Bildir'),
              ),
            ],
          );
        },
      ),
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
            Text(
              '${p.name} - Hareket geçmişi',
              style: Theme.of(d).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (hata != null)
              Text(
                hata,
                style: TextStyle(color: Theme.of(d).colorScheme.error),
              ),
            if (hareketler != null && hareketler.isEmpty)
              const Text('Henüz hareket kaydı yok.'),
            if (hareketler != null)
              for (final h in hareketler)
                ListTile(
                  leading: Icon(
                    switch (h.type) {
                      'IN' => Icons.add_circle_outline,
                      'OUT' => Icons.remove_circle_outline,
                      _ => Icons.sync_alt,
                    },
                    color: switch (h.type) {
                      'IN' => Colors.green,
                      'OUT' => Colors.redAccent,
                      _ => null,
                    },
                  ),
                  title: Text('${h.typeLabel} • ${h.quantity}'),
                  subtitle: Text(
                    '${h.date.day.toString().padLeft(2, '0')}.${h.date.month.toString().padLeft(2, '0')}.${h.date.year} ${h.date.hour.toString().padLeft(2, '0')}:${h.date.minute.toString().padLeft(2, '0')}'
                    '${h.description == null || h.description!.isEmpty ? '' : '\n${h.description}'}',
                  ),
                  isThreeLine:
                      h.description != null && h.description!.isNotEmpty,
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
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok == true && await st.remove(p) && c.mounted)
      snack(c, 'Ürün silindi.');
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _kategoriler(BuildContext c) {
    // Seçili kategori listeden kalkmışsa veya null ise null ('Tümü') olarak kalır.
    final secili =
        (st.filter != null && st.cats.contains(st.filter)) ? st.filter : null;

    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String?>(
            key: ValueKey('kat-${st.cats.length}-$secili'),
            initialValue: secili,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Kategori',
              prefixIcon: Icon(Icons.category_outlined),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Tümü'),
              ),
              for (final k in st.cats)
                DropdownMenuItem<String?>(
                  value: k,
                  child: Text(k, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) {
              if (v == null) {
                st.go('stock');
              } else {
                st.go('stock', cat: v);
              }
            },
          ),
        ),
        if (st.isAdmin) ...[
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'Kategori ekle',
            icon: const Icon(Icons.add),
            onPressed: () => kategoriDialog(c),
          ),
          if (secili != null)
            PopupMenuButton<String>(
              tooltip: 'Kategori işlemleri',
              onSelected: (v) => v == 'a'
                  ? kategoriDialog(c, secili)
                  : kategoriSil(c, secili),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'a', child: Text('Yeniden adlandır')),
                PopupMenuItem(value: 's', child: Text('Kategoriyi sil')),
              ],
            ),
        ],
      ],
    );
  }

  Widget _urun(BuildContext c, Product p) {
    final renk = catColor(st.catIndex(p.cat));
    final tema = Theme.of(c);
    final adetRengi = p.low ? Colors.redAccent : tema.colorScheme.primary;

    return box(
      c,
      p: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: renk.withValues(alpha: .18),
              child: Icon(catIcon(p.cat), color: renk, size: 20),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  softWrap: true,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  p.cat,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 12,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (p.low)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Kritik (alt limit ${p.min})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Adedi düzenle',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => adetDialog(c, p),
              child: Container(
                constraints: const BoxConstraints(minWidth: 52),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: adetRengi.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: adetRengi.withValues(alpha: 0.45),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${p.qty}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: adetRengi,
                  ),
                ),
              ),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => switch (v) {
              'e' => urunDialog(c, p),
              'd' => sil(c, p),
              'h' => hasarDialog(c, p),
              _ => gecmisGoster(c, p), // 'g'
            },
            itemBuilder: (_) => [
              if (st.isAdmin)
                const PopupMenuItem(value: 'e', child: Text('Düzenle')),
              if (st.isAdmin)
                const PopupMenuItem(value: 'd', child: Text('Sil')),
              const PopupMenuItem(value: 'h', child: Text('Hasar/fire bildir')),
              const PopupMenuItem(value: 'g', child: Text('Hareket geçmişi')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _icerik(BuildContext c) {
    final q = kucukHarf(ara.trim());
    final l = st.items
        .where(
          (p) =>
              (st.filter == null || p.cat == st.filter) &&
              kucukHarf(p.name).contains(q),
        )
        .toList();
    return Stack(
      children: [
        LayoutBuilder(
          builder: (c, k) {
            final cols = k.maxWidth >= 800 ? 2 : 1;
            final cw = (k.maxWidth - 40 - (cols - 1) * 12) / cols;
            return RefreshIndicator(
              onRefresh: st.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                children: [
                  Text(
                    'Stoklar',
                    style: Theme.of(c)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Ürün ara',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => ara = v),
                  ),
                  const SizedBox(height: 12),
                  _kategoriler(c),
                  const SizedBox(height: 16),
                  if (l.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: st.loading
                            ? const CircularProgressIndicator()
                            : const Text('Gösterilecek ürün yok.'),
                      ),
                    ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final p in l)
                        SizedBox(width: cw, child: _urun(c, p)),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        if (st.isAdmin)
          Positioned(
            right: 20,
            bottom: 20,
            child: FloatingActionButton.extended(
              onPressed: () => urunDialog(c),
              icon: const Icon(Icons.add),
              label: const Text('Ürün ekle'),
            ),
          ),
      ],
    );
  }
}

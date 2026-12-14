import 'package:flutter/material.dart';
import 'dart:math';
import 'models.dart';
import 'state.dart';
import 'tema.dart';

class StockPage extends StatefulWidget {
  const StockPage({super.key});
  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  String q = '';
  bool _savingCategory = false;

  Future<void> addCategoryDialog(BuildContext c) async {
    if (_savingCategory) return;
    final ctrl = TextEditingController();
    String? err;

    await showDialog(
      context: c,
      barrierDismissible: !_savingCategory,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('Kategori ekle'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Kategori adı',
              errorText: err,
            ),
            onSubmitted: (_) async {
              await _submitCategory(
                context: c,
                dialogContext: d,
                rawName: ctrl.text,
                setDialogState: set,
                onError: (msg) => err = msg,
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: _savingCategory ? null : () => Navigator.pop(d),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: _savingCategory
                  ? null
                  : () async {
                      await _submitCategory(
                        context: c,
                        dialogContext: d,
                        rawName: ctrl.text,
                        setDialogState: set,
                        onError: (msg) => err = msg,
                      );
                    },
              child: _savingCategory
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitCategory({
    required BuildContext context,
    required BuildContext dialogContext,
    required String rawName,
    required void Function(void Function()) setDialogState,
    required void Function(String?) onError,
  }) async {
    final name = rawName.trim();
    if (name.isEmpty) {
      setDialogState(() => onError('Kategori adı boş olamaz.'));
      return;
    }

    final exists = st.categories.any((x) => x.toLowerCase() == name.toLowerCase());
    if (exists) {
      setDialogState(() => onError('Bu kategori zaten mevcut.'));
      return;
    }

    setDialogState(() {
      onError(null);
      _savingCategory = true;
    });
    if (mounted) setState(() {});

    try {
      // Backend bağlantısı: state / repository üzerinden API isteği atılır
      final ok = await st.addCategory(name);
      if (!context.mounted || !dialogContext.mounted) return;

      if (ok) {
        Navigator.pop(dialogContext);
        snack(context, '"$name" kategorisi eklendi.');
      } else {
        setDialogState(
            () => onError('Kategori backend tarafında kaydedilemedi.'));
      }
    } catch (e) {
      if (!dialogContext.mounted) return;
      setDialogState(() => onError('Bağlantı hatası: $e'));
    } finally {
      _savingCategory = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> editDialog(BuildContext c, [Product? p]) async {
    final n = TextEditingController(text: p?.name);
    final qt = TextEditingController(text: '${p?.qty ?? 0}');
    final mn = TextEditingController(text: '${p?.min ?? st.defaultMin}');
    final catList = st.categories;
    var cat = p?.cat ?? (catList.isNotEmpty ? catList[0] : '');
    await showDialog(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text(p == null ? 'Ürün ekle' : 'Ürünü düzenle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: n,
                  decoration: const InputDecoration(labelText: 'Ürün adı')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: catList.contains(cat)
                    ? cat
                    : (catList.isNotEmpty ? catList.first : null),
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: [
                  for (final x in catList)
                    DropdownMenuItem(value: x, child: Text(x))
                ],
                onChanged: (v) => set(() => cat = v!),
              ),
              const SizedBox(height: 12),
              TextField(
                  controller: qt,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Stok miktarı')),
              const SizedBox(height: 12),
              TextField(
                  controller: mn,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Kritik seviye')),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(d), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () {
                if (n.text.trim().isEmpty || cat.isEmpty) return;
                final qv = max(0, int.tryParse(qt.text) ?? 0),
                    mv = max(0, int.tryParse(mn.text) ?? 0);
                if (p == null) {
                  st.add(Product('${DateTime.now().microsecondsSinceEpoch}',
                      n.text.trim(), cat, qv, mv));
                } else if (st.isAdmin) {
                  p
                    ..name = n.text.trim()
                    ..cat = cat
                    ..categoryId = null
                    ..qty = qv
                    ..min = mv;
                  st.edit(p);
                }
                Navigator.pop(d);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> qtyDialog(BuildContext c, Product p) async {
    final t = TextEditingController(text: '${p.qty}');
    await showDialog(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(p.name),
        content: TextField(
            controller: t,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Yeni stok miktarı')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              st.setQty(p, int.tryParse(t.text) ?? p.qty);
              Navigator.pop(d);
            },
            child: const Text('Güncelle'),
          ),
        ],
      ),
    );
  }

  Future<void> confirmDelete(BuildContext c, Product p) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Ürünü sil'),
        content: Text('${p.name} stoktan silinsin mi?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok == true && await st.remove(p) && c.mounted)
      snack(c, '${p.name} silindi.');
  }

  @override
  Widget build(BuildContext ctx) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _icerik(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    final list = st.items
        .where((p) =>
            (st.filter == null || p.cat == st.filter) &&
            p.name.toLowerCase().contains(q.toLowerCase()))
        .toList();
    return Stack(children: [
      LayoutBuilder(builder: (c, k) {
        final cols = k.maxWidth >= 800 ? 2 : 1;
        final cw = (k.maxWidth - 40 - (cols - 1) * 12) / cols;
        return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
            children: [
              TextField(
                onChanged: (v) => setState(() => q = v),
                decoration: const InputDecoration(
                    hintText: 'Ürün ara', prefixIcon: Icon(Icons.search)),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  if (st.isAdmin)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.add, size: 18),
                        label: const Text('Kategori ekle'),
                        onPressed: () => addCategoryDialog(c),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('Tümü'),
                      selected: st.filter == null,
                      onSelected: (_) => st.go('stock'),
                    ),
                  ),
                  for (final k in st.categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(k),
                        selected: st.filter == k,
                        onSelected: (_) => st.go('stock', cat: k),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: Text('Ürün bulunamadı.'))),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final p in list)
                  SizedBox(
                    width: cw,
                    child: box(
                      c,
                      p: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                      Row(children: [
                        CircleAvatar(
                          backgroundColor: catColors[p.ciOf(st.categories) % catColors.length]
                              .withValues(alpha: .2),
                          child: Icon(catIcons[p.ciOf(st.categories) % catIcons.length],
                              color: catColors[p.ciOf(st.categories) % catColors.length]),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                Text(
                                    p.low
                                        ? 'Kritik • alt limit ${p.min}'
                                        : p.cat,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color:
                                            p.low ? Colors.redAccent : null)),
                              ]),
                        ),
                        IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => st.setQty(p, p.qty - 1)),
                        InkWell(
                            onTap: () => qtyDialog(c, p),
                            child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Text('${p.qty}',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: cs.primary)))),
                        IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () => st.setQty(p, p.qty + 1)),
                        if (st.isAdmin)
                          PopupMenuButton<String>(
                            onSelected: (v) => v == 'e'
                                ? editDialog(c, p)
                                : confirmDelete(c, p),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'e', child: Text('Düzenle')),
                              PopupMenuItem(value: 'd', child: Text('Sil'))
                            ],
                          ),
                      ]),
                    ),
                  ),
              ]),
            ]);
      }),
      if (st.isAdmin)
        Positioned(
            right: 20,
            bottom: 20,
            child: FloatingActionButton.extended(
                onPressed: () => editDialog(c),
                icon: const Icon(Icons.add),
                label: const Text('Ürün ekle'))),
    ]);
  }
}

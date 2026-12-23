import 'package:flutter/material.dart';

import 'models.dart';
import 'state.dart';
import 'tema.dart';
import 'validators.dart';

class StaffPage extends StatelessWidget {
  const StaffPage({super.key});

  Future<void> addDialog(BuildContext c) async {
    final n = TextEditingController(),
        u = TextEditingController(),
        p = TextEditingController();
    var role = Role.worker, hide = true;
    String? err;
    await showDialog(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('Çalışan ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: n,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Ad Soyad'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: u,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-posta',
                    hintText: 'ad@firma.com',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: p,
                  obscureText: hide,
                  decoration: InputDecoration(
                    labelText: 'Şifre',
                    suffixIcon: IconButton(
                      icon: Icon(
                        hide ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => set(() => hide = !hide),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<Role>(
                  segments: const [
                    ButtonSegment(value: Role.worker, label: Text('Çalışan')),
                    ButtonSegment(value: Role.admin, label: Text('Admin')),
                  ],
                  selected: {role},
                  onSelectionChanged: (v) => set(() => role = v.first),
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
              onPressed: () => Navigator.pop(d),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () async {
                final e = await st.addUser(n.text, u.text, p.text, role);
                if (!d.mounted) return;
                if (e != null) {
                  set(() => err = e);
                  return;
                }
                Navigator.pop(d);
                if (c.mounted) snack(c, '${n.text.trim()} eklendi.');
              },
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> passDialog(BuildContext c, User t) async {
    if (!st.isAdmin) return; // şifreyi sadece admin değiştirebilir
    final form = GlobalKey<FormState>();
    final p = TextEditingController();
    final p2 = TextEditingController();
    bool hide = true, busy = false;
    String? err;

    final ok = await showDialog<bool>(
      context: c,
      barrierDismissible: false,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text('${t.name} için yeni şifre'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: p,
                    autofocus: true,
                    obscureText: hide,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: validatePassword,
                    decoration: InputDecoration(
                      labelText: 'Yeni şifre',
                      helperText:
                          'En az 8 karakter, büyük harf, küçük harf ve rakam',
                      helperMaxLines: 2,
                      suffixIcon: IconButton(
                        icon: Icon(
                          hide ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () => set(() => hide = !hide),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: p2,
                    obscureText: hide,
                    validator: (v) =>
                        v != p.text ? 'Şifreler aynı değil.' : null,
                    decoration: const InputDecoration(
                      labelText: 'Yeni şifre (tekrar)',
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
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(d, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!form.currentState!.validate()) return;
                      set(() {
                        busy = true;
                        err = null;
                      });
                      final e = await st.setPassword(t, p.text);
                      if (!d.mounted) return;
                      if (e != null) {
                        set(() {
                          busy = false;
                          err = e;
                        });
                        return;
                      }
                      Navigator.pop(d, true);
                    },
              child: busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Güncelle'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && c.mounted) snack(c, 'Şifre güncellendi.');
  }

  Future<void> delDialog(BuildContext c, User t) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Hesabı sil'),
        content: Text(
          '${t.name} hesabı silinsin mi? Bu kişi artık giriş yapamaz.',
        ),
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
    if (ok == true && await st.removeUser(t) && c.mounted)
      snack(c, '${t.name} silindi.');
  }

  @override
  Widget build(BuildContext ctx) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _icerik(BuildContext c) {
    if (!st.isAdmin)
      return const Center(child: Text('Bu sayfaya erişim yetkiniz yok.'));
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
                    'Çalışanlar',
                    style: Theme.of(c)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text('${st.users.length} hesap kayıtlı'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final t in st.users)
                        SizedBox(
                          width: cw,
                          child: box(
                            c,
                            p: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                            Row(
                              children: [
                                CircleAvatar(
                                  child: Text(
                                    t.name.isEmpty
                                        ? '?'
                                        : t.name[0].toUpperCase(),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.name +
                                            (t.id == st.user?.id
                                                ? ' (sen)'
                                                : ''),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${t.u} • ${t.role == Role.admin ? 'Admin' : 'Çalışan'}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (v) => v == 'p'
                                      ? passDialog(c, t)
                                      : delDialog(c, t),
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'p',
                                      child: Text('Şifreyi değiştir'),
                                    ),
                                    if (t.id != st.user?.id)
                                      const PopupMenuItem(
                                        value: 'd',
                                        child: Text('Hesabı sil'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        Positioned(
          right: 20,
          bottom: 20,
          child: FloatingActionButton.extended(
            onPressed: () => addDialog(c),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Çalışan ekle'),
          ),
        ),
      ],
    );
  }
}

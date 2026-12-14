import 'package:flutter/material.dart';
import 'models.dart';
import 'state.dart';
import 'tema.dart';

class BakimPage extends StatefulWidget {
  const BakimPage({super.key});
  @override
  State<BakimPage> createState() => _BakimPageState();
}

class _BakimPageState extends State<BakimPage> {
  int f = 0;
  static const filtreler = ['Bugün', 'Yaklaşan', 'Tamamlanan'];

  bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String fmt(DateTime d) {
    final n = DateTime.now();
    if (_same(d, n)) return 'Bugün ${_hm(d)}';
    if (_same(d, n.add(const Duration(days: 1)))) return 'Yarın ${_hm(d)}';
    if (_same(d, n.subtract(const Duration(days: 1)))) return 'Dün ${_hm(d)}';
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} ${_hm(d)}';
  }

  (String, Color) durum(JobStatus s, Color p) => switch (s) {
        JobStatus.planned => ('Planlı', const Color(0xFF2F6F8F)),
        JobStatus.inProgress => ('Devam ediyor', p),
        JobStatus.done => ('Tamamlandı', const Color(0xFF5E6E65)),
      };

  DateTime get _yarin {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1);
  }

  List<MaintenanceJob> get liste {
    final l = st.jobs.where((j) {
      if (f == 2) return j.status == JobStatus.done;
      if (j.status == JobStatus.done) return false;
      return f == 0 ? j.when.isBefore(_yarin) : !j.when.isBefore(_yarin);
    }).toList();
    l.sort((a, b) => a.when.compareTo(b.when));
    return l;
  }

  void durumSecimi(BuildContext c, MaintenanceJob j) {
    showModalBottomSheet(
      context: c,
      builder: (d) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(j.site, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(j.task)),
          for (final s in JobStatus.values)
            ListTile(
              leading: Icon(j.status == s ? Icons.radio_button_checked : Icons.radio_button_off),
              title: Text(durum(s, Theme.of(c).colorScheme.primary).$1),
              onTap: () {
                Navigator.pop(d);
                st.setJobStatus(j, s);
              },
            ),
          if (j.status == JobStatus.done)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('Kaydı sil'),
              onTap: () {
                Navigator.pop(d);
                sil(c, j);
              },
            ),
        ]),
      ),
    );
  }

  Future<void> sil(BuildContext c, MaintenanceJob j) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Kaydı sil'),
        content: Text('${j.site} - ${j.task} kaydı silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok == true && await st.removeJob(j) && c.mounted) snack(c, 'Kayıt silindi.');
  }

  Future<void> hepsiniSil(BuildContext c) async {
    final n = liste.length;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Tamamlananları temizle'),
        content: Text('Tamamlanan $n kayıt silinsin mi? Bu işlem geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hepsini sil')),
        ],
      ),
    );
    if (ok != true) return;
    for (final j in List.of(liste)) {
      await st.removeJob(j);
    }
    if (c.mounted) snack(c, 'Tamamlanan kayıtlar silindi.');
  }

  Future<void> ekleDialog(BuildContext c) async {
    final site = TextEditingController(), task = TextEditingController();
    var when = DateTime.now().add(const Duration(hours: 1));
    String? whoId = st.users.isEmpty ? null : st.users.first.id;
    String? err;
    await showDialog(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('Bakım ekle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: site, decoration: const InputDecoration(labelText: 'Yer / müşteri')),
              const SizedBox(height: 12),
              TextField(controller: task, decoration: const InputDecoration(labelText: 'Yapılacak iş')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(fmt(when)),
                onPressed: () async {
                  final day = await showDatePicker(context: d, initialDate: when, firstDate: DateTime.now().subtract(const Duration(days: 30)), lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (day == null || !d.mounted) return;
                  final t = await showTimePicker(context: d, initialTime: TimeOfDay.fromDateTime(when));
                  if (t == null) return;
                  set(() => when = DateTime(day.year, day.month, day.day, t.hour, t.minute));
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: whoId,
                decoration: const InputDecoration(labelText: 'Görevli'),
                items: [for (final u in st.users) DropdownMenuItem(value: u.id, child: Text(u.name))],
                onChanged: (v) => set(() => whoId = v),
              ),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: TextStyle(color: Theme.of(d).colorScheme.error))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () async {
                final selected = st.users.where((u) => u.id == whoId);
                final assigneeName = selected.isNotEmpty ? selected.first.name : '-';
                final e = await st.addJob(MaintenanceJob(
                  id: '',
                  site: site.text.trim(),
                  task: task.text.trim(),
                  assignee: assigneeName,
                  assigneeId: whoId,
                  when: when,
                ));
                if (!d.mounted) return;
                if (e != null) {
                  set(() => err = e);
                  return;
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

  @override
  Widget build(BuildContext ctx) => ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _icerik(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    final acik = st.jobs.where((j) => j.status != JobStatus.done);
    final bugun = acik.where((j) => j.when.isBefore(_yarin)).length;
    final hafta = acik.where((j) => j.when.isBefore(_yarin.add(const Duration(days: 6)))).length;
    final l = liste;
    return Stack(children: [
      LayoutBuilder(builder: (c, k) {
        final cols = k.maxWidth >= 800 ? 2 : 1;
        final cw = (k.maxWidth - 40 - (cols - 1) * 12) / cols;
        Widget ozet(String t, int v) => Expanded(
              child: box(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontSize: 12)),
                Text('$v', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                const Text('iş planlı', style: TextStyle(fontSize: 11)),
              ])),
            );
        return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 96), children: [
          Text('Bakım', style: Theme.of(c).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
          const Text('Planlı bakım işleri'),
          if (!st.isAdmin) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Salt okunur: bu sayfada değişiklik yapamazsın.', style: TextStyle(fontSize: 12))),
          const SizedBox(height: 14),
          Row(children: [ozet('Bugün', bugun), const SizedBox(width: 12), ozet('Bu hafta', hafta)]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < filtreler.length; i++) ChoiceChip(label: Text(filtreler[i]), selected: f == i, onSelected: (_) => setState(() => f = i)),
          ]),
          const SizedBox(height: 12),
          if (st.isAdmin && f == 2 && l.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(icon: const Icon(Icons.delete_sweep_outlined), label: const Text('Tamamlananları temizle'), onPressed: () => hepsiniSil(c)),
            ),
          if (l.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Bu listede iş yok.'))),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final j in l)
              SizedBox(
                width: cw,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: st.isAdmin ? () => durumSecimi(c, j) : null, // çalışan sadece görür
                  child: box(c, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      CircleAvatar(backgroundColor: durum(j.status, cs.primary).$2.withValues(alpha: .15), child: Icon(Icons.build_outlined, color: durum(j.status, cs.primary).$2)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(j.site, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(j.task, style: const TextStyle(fontSize: 12)),
                      ])),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: durum(j.status, cs.primary).$2.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
                        child: Text(durum(j.status, cs.primary).$1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: durum(j.status, cs.primary).$2)),
                      ),
                      if (st.isAdmin && j.status == JobStatus.done) IconButton(tooltip: 'Sil', icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () => sil(c, j)),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      const Icon(Icons.schedule, size: 14),
                      const SizedBox(width: 4),
                      Text(fmt(j.when), style: const TextStyle(fontSize: 12)),
                      const SizedBox(width: 16),
                      const Icon(Icons.person_outline, size: 14),
                      const SizedBox(width: 4),
                      Text(j.assignee, style: const TextStyle(fontSize: 12)),
                    ]),
                  ])),
                ),
              ),
          ]),
        ]);
      }),
      if (st.isAdmin) Positioned(right: 20, bottom: 20, child: FloatingActionButton.extended(onPressed: () => ekleDialog(c), icon: const Icon(Icons.add), label: const Text('Bakım ekle'))),
    ]);
  }
}

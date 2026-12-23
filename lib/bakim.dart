import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

  bool _same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String fmt(DateTime d) {
    final n = DateTime.now();
    if (_same(d, n)) return 'Bugün ${_hm(d)}';
    if (_same(d, n.add(const Duration(days: 1)))) return 'Yarın ${_hm(d)}';
    if (_same(d, n.subtract(const Duration(days: 1)))) return 'Dün ${_hm(d)}';
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} ${_hm(d)}';
  }

  /// Periyot/ürün gibi ikincil bilgiler için küçük etiket.
  Widget _etiket(BuildContext c, IconData i, String metin, {Color? renk}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: (renk ?? Theme.of(c).dividerColor).withValues(alpha: .15),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 12, color: renk),
        const SizedBox(width: 4),
        Text(metin, style: TextStyle(fontSize: 11, color: renk)),
      ],
    ),
  );

  (String, Color) durum(JobStatus s, Color p) => switch (s) {
    JobStatus.planned => ('Planlı', const Color(0xFF2F6F8F)),
    JobStatus.waiting => ('Bekliyor', const Color(0xFFB8860B)),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                j.site,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(j.task),
            ),
            for (final s in JobStatus.values)
              ListTile(
                leading: Icon(
                  j.status == s
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(durum(s, Theme.of(c).colorScheme.primary).$1),
                subtitle: s == JobStatus.done && !st.isAdmin
                    ? const Text('Tamamlanan işi yalnızca yönetici geri alabilir.')
                    : null,
                onTap: () {
                  Navigator.pop(d);
                  st.setJobStatus(j, s);
                },
              ),
            if (st.isAdmin && j.status != JobStatus.done)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Düzenle'),
                onTap: () {
                  Navigator.pop(d);
                  ekleDialog(c, j);
                },
              ),
            if (st.isAdmin && j.period != JobPeriod.none)
              ListTile(
                leading: const Icon(Icons.repeat_outlined),
                title: const Text('Periyodu durdur'),
                subtitle: Text('Şu an: ${j.periodLabel}'),
                onTap: () async {
                  Navigator.pop(d);
                  if (await st.stopJobPeriod(j) && c.mounted)
                    snack(c, 'Periyodik tekrar durduruldu.');
                },
              ),
            if (st.isAdmin && j.status == JobStatus.done)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: Colors.redAccent,
                ),
                title: const Text('Kaydı sil'),
                onTap: () {
                  Navigator.pop(d);
                  sil(c, j);
                },
              ),
          ],
        ),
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
    if (ok == true && await st.removeJob(j) && c.mounted)
      snack(c, 'Kayıt silindi.');
  }

  Future<void> hepsiniSil(BuildContext c) async {
    final n = liste.length;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Tamamlananları temizle'),
        content: Text(
          'Tamamlanan $n kayıt silinsin mi? Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Hepsini sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    for (final j in List.of(liste)) {
      if (!await st.removeJob(j)) return; // hata mesajı üstteki çubukta görünür
    }
    if (c.mounted) snack(c, 'Tamamlanan kayıtlar silindi.');
  }

  /// Bakım ekler veya düzenler. [eski] null ise yeni bakım.
  Future<void> ekleDialog(BuildContext c, [MaintenanceJob? eski]) async {
    final site = TextEditingController(text: eski?.site),
        task = TextEditingController(text: eski?.task);
    var when = eski?.when ?? DateTime.now().add(const Duration(hours: 1));
    final gorevliler = st.activeUsers;
    // Görevli id ile seçilir. Düzenlenen işin görevlisi pasifse yeniden seçim istenir.
    String? who = eski == null
        ? gorevliler.firstOrNull?.id
        : gorevliler.where((u) => u.id == eski.assigneeId).firstOrNull?.id;
    var period = eski?.period ?? JobPeriod.none;
    final aralik = TextEditingController(text: '${eski?.periodInterval ?? 10}');
    var birim = eski?.periodUnit ?? JobPeriodUnit.day;
    String? productId = eski?.productId; // opsiyonel: bu bakımla ilişkili ürün
    String? err;
    var busy = false; // çift dokunuşta iki kayıt oluşmasın
    await showDialog(
      context: c,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text(eski == null ? 'Bakım ekle' : 'Bakımı düzenle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: site,
                  decoration: const InputDecoration(labelText: 'Yer / müşteri'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: task,
                  decoration: const InputDecoration(labelText: 'Yapılacak iş'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text(fmt(when)),
                  onPressed: () async {
                    final n = DateTime.now();
                    final bugun = DateTime(n.year, n.month, n.day);
                    final sinir = bugun.add(const Duration(days: 365));
                    final day = await showDatePicker(
                      context: d,
                      initialDate: when.isBefore(bugun) ? bugun : when,
                      firstDate: bugun, // geçmiş günler seçilemez
                      lastDate: when.isAfter(sinir) ? when : sinir,
                    );
                    if (day == null || !d.mounted) return;
                    final t = await zamanSec(
                      d,
                      day,
                      TimeOfDay.fromDateTime(when),
                    );
                    if (t == null) return;
                    set(() {
                      err = null;
                      when = DateTime(
                        day.year,
                        day.month,
                        day.day,
                        t.hour,
                        t.minute,
                      );
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: who,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Görevli'),
                  items: [
                    for (final u in gorevliler)
                      DropdownMenuItem(
                        value: u.id,
                        child: Text(
                          st.userLabel(u),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => set(() => who = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<JobPeriod>(
                  initialValue: period,
                  decoration: const InputDecoration(labelText: 'Tekrarlama'),
                  items: [
                    for (final p in JobPeriod.values)
                      DropdownMenuItem(value: p, child: Text(p.label)),
                  ],
                  onChanged: (v) => set(() => period = v ?? JobPeriod.none),
                ),
                if (period == JobPeriod.custom) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: aralik,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(3),
                          ],
                          decoration: const InputDecoration(labelText: 'Her'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<JobPeriodUnit>(
                          initialValue: birim,
                          decoration: const InputDecoration(labelText: 'Birim'),
                          items: [
                            for (final b in JobPeriodUnit.values)
                              DropdownMenuItem(value: b, child: Text(b.label)),
                          ],
                          onChanged: (v) => set(() => birim = v ?? birim),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: productId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'İlgili ürün (opsiyonel)',
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Yok')),
                    // İşe bağlı ürün sonradan silinmiş olabilir.
                    if (eski?.productId != null &&
                        !st.items.any((p) => p.id == eski!.productId))
                      DropdownMenuItem(
                        value: eski!.productId,
                        child: Text('${eski.productName ?? 'Ürün'} (silinmiş)'),
                      ),
                    for (final p in st.items)
                      DropdownMenuItem(
                        value: p.id,
                        child: Text(p.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => set(() => productId = v),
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
              onPressed: busy
                  ? null
                  : () async {
                      final ozel = period == JobPeriod.custom;
                      final her = int.tryParse(aralik.text);
                      if (ozel && (her == null || her < 1 || her > 365)) {
                        set(() => err = 'Tekrarlama aralığı 1-365 arasında olmalı.');
                        return;
                      }
                      set(() => busy = true);
                      final yeni = MaintenanceJob(
                        id: eski?.id ?? '',
                        site: site.text.trim(),
                        task: task.text.trim(),
                        assignee: gorevliler
                                .where((u) => u.id == who)
                                .firstOrNull
                                ?.name ??
                            '-',
                        assigneeId: who ?? '',
                        address: eski?.address,
                        status: eski?.status ?? JobStatus.planned,
                        when: when,
                        period: period,
                        periodInterval: ozel ? her : null,
                        periodUnit: ozel ? birim : null,
                        periodEndDate: period == JobPeriod.none
                            ? null
                            : eski?.periodEndDate,
                        productId: productId,
                      );
                      final e = eski == null
                          ? await st.addJob(yeni)
                          : await st.updateJob(eski, yeni);
                      if (!d.mounted) return;
                      if (e != null) {
                        set(() {
                          busy = false;
                          err = e;
                        });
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
  Widget build(BuildContext ctx) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _icerik(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    final acik = st.jobs.where((j) => j.status != JobStatus.done);
    final bugun = acik.where((j) => j.when.isBefore(_yarin)).length;
    final hafta = acik
        .where((j) => j.when.isBefore(_yarin.add(const Duration(days: 6))))
        .length;
    final l = liste;
    return Stack(
      children: [
        LayoutBuilder(
          builder: (c, k) {
            final cols = k.maxWidth >= 800 ? 2 : 1;
            final cw = (k.maxWidth - 40 - (cols - 1) * 12) / cols;
            Widget ozet(String t, int v) => Expanded(
              child: box(
                c,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t, style: const TextStyle(fontSize: 12)),
                    Text(
                      '$v',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text('iş planlı', style: TextStyle(fontSize: 11)),
                  ],
                ),
              ),
            );
            return RefreshIndicator(
              onRefresh: st.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
                children: [
                  Text(
                    'Bakım',
                    style: Theme.of(c).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                  const Text('Planlı bakım işleri'),
                  if (!st.isAdmin)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Sana atanan işlere dokunarak durumunu değiştirebilirsin.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      ozet('Bugün', bugun),
                      const SizedBox(width: 12),
                      ozet('Bu hafta', hafta),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var i = 0; i < filtreler.length; i++)
                        ChoiceChip(
                          label: Text(filtreler[i]),
                          selected: f == i,
                          onSelected: (_) => setState(() => f = i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (st.isAdmin && f == 2 && l.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: const Text('Tamamlananları temizle'),
                        onPressed: () => hepsiniSil(c),
                      ),
                    ),
                  if (l.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: Text('Bu listede iş yok.')),
                    ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final j in l)
                        SizedBox(
                          width: cw,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: st.canChangeStatus(j)
                                ? () => durumSecimi(c, j)
                                : null, // çalışan başkasının işini sadece görür
                            child: box(
                              c,
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: durum(
                                          j.status,
                                          cs.primary,
                                        ).$2.withValues(alpha: .15),
                                        child: Icon(
                                          Icons.build_outlined,
                                          color: durum(j.status, cs.primary).$2,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              j.site,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              j.task,
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: durum(
                                            j.status,
                                            cs.primary,
                                          ).$2.withValues(alpha: .15),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          durum(j.status, cs.primary).$1,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: durum(
                                              j.status,
                                              cs.primary,
                                            ).$2,
                                          ),
                                        ),
                                      ),
                                      if (st.isAdmin &&
                                          j.status == JobStatus.done)
                                        IconButton(
                                          tooltip: 'Sil',
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.redAccent,
                                          ),
                                          onPressed: () => sil(c, j),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      const Icon(Icons.schedule, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        fmt(j.when),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      const SizedBox(width: 16),
                                      const Icon(
                                        Icons.person_outline,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          j.assignee,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (j.overdue ||
                                      j.period != JobPeriod.none ||
                                      j.productName != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          if (j.overdue)
                                            _etiket(
                                              c,
                                              Icons.warning_amber_rounded,
                                              'Gecikti',
                                              renk: cs.error,
                                            ),
                                          if (j.period != JobPeriod.none)
                                            _etiket(
                                              c,
                                              Icons.repeat_outlined,
                                              j.periodLabel,
                                            ),
                                          if (j.productName != null)
                                            _etiket(
                                              c,
                                              Icons.inventory_2_outlined,
                                              j.productName!,
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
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
        if (st.isAdmin)
          Positioned(
            right: 20,
            bottom: 20,
            child: FloatingActionButton.extended(
              onPressed: () => ekleDialog(c),
              icon: const Icon(Icons.add),
              label: const Text('Bakım ekle'),
            ),
          ),
      ],
    );
  }
}

/// Geçmiş saatleri pasif gösteren saat seçici. Dakikalar 5'er 5'er.
Future<TimeOfDay?> zamanSec(BuildContext c, DateTime day, TimeOfDay initial) {
  final now = DateTime.now();
  final bugun =
      day.year == now.year && day.month == now.month && day.day == now.day;

  bool saatGecerli(int h) =>
      !bugun || h > now.hour || (h == now.hour && now.minute <= 55);
  bool dkGecerli(int h, int m) =>
      !bugun || h > now.hour || (h == now.hour && m >= now.minute);
  int? ilkDk(int h) {
    for (var x = 0; x < 60; x += 5) {
      if (dkGecerli(h, x)) return x;
    }
    return null;
  }

  int? h = saatGecerli(initial.hour) ? initial.hour : null;
  if (h == null) {
    for (var i = 0; i < 24; i++) {
      if (saatGecerli(i)) {
        h = i;
        break;
      }
    }
  }
  int? m = h == null
      ? null
      : (dkGecerli(h, (initial.minute ~/ 5) * 5)
            ? (initial.minute ~/ 5) * 5
            : ilkDk(h));

  return showDialog<TimeOfDay>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => AlertDialog(
        title: const Text('Saat seç'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Saat'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < 24; i++)
                    ChoiceChip(
                      label: Text(i.toString().padLeft(2, '0')),
                      selected: h == i,
                      onSelected: saatGecerli(i)
                          ? (_) => set(() {
                              h = i;
                              if (m == null || !dkGecerli(i, m!)) m = ilkDk(i);
                            })
                          : null, // geçmiş saat: tıklanamaz
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Dakika'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var x = 0; x < 60; x += 5)
                    ChoiceChip(
                      label: Text(x.toString().padLeft(2, '0')),
                      selected: m == x,
                      onSelected: h != null && dkGecerli(h!, x)
                          ? (_) => set(() => m = x)
                          : null,
                    ),
                ],
              ),
              if (h == null)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Bugün için uygun saat kalmadı.'),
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
            onPressed: h != null && m != null
                ? () => Navigator.pop(d, TimeOfDay(hour: h!, minute: m!))
                : null,
            child: const Text('Tamam'),
          ),
        ],
      ),
    ),
  );
}

import 'package:flutter/material.dart';

import 'models.dart';
import 'state.dart';

/// Bildirim panelini açar; panel kapanınca gösterilen bildirimler okundu sayılır.
Future<void> bildirimleriAc(BuildContext c) async {
  final liste = st.panelNotifications;
  await showModalBottomSheet(
    context: c,
    builder: (_) => Alerts(liste),
  );
  await st.markNotificationsRead([
    for (final n in liste)
      if (!n.isRead) n.id,
  ]);
}

class Alerts extends StatelessWidget {
  final List<AppNotification> liste;
  const Alerts(this.liste, {super.key});

  bool _rapor(AppNotification n) => n is TaskNotification && n.isReport;

  Widget _ikon(BuildContext c, AppNotification n) {
    if (n is! StockNotification) {
      return Icon(
        _rapor(n) ? Icons.summarize_outlined : Icons.assignment_ind_outlined,
        color: Theme.of(c).colorScheme.primary,
      );
    }
    return n.resolved
        ? const Icon(Icons.check_circle_outline, color: Colors.green)
        : const Icon(Icons.warning_amber_rounded, color: Colors.redAccent);
  }

  String _zaman(DateTime d) {
    final fark = DateTime.now().difference(d);
    if (fark.inMinutes < 1) return 'Az önce';
    if (fark.inHours < 1) return '${fark.inMinutes} dk önce';
    if (fark.inDays < 1) return '${fark.inHours} sa önce';
    if (fark.inDays < 7) return '${fark.inDays} gün önce';
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  }

  @override
  Widget build(BuildContext c) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(20),
      shrinkWrap: true,
      children: [
        Text('Bildirimler', style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 4),
        if (liste.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Henüz bildirim yok.'),
          ),
        for (final n in liste)
          ListTile(
            leading: _ikon(c, n),
            title: Text(
              n.title,
              style: TextStyle(
                fontWeight: n.isRead ? FontWeight.normal : FontWeight.w700,
              ),
            ),
            subtitle: Text('${n.message}\n${_zaman(n.createdAt)}'),
            onTap: () {
              Navigator.pop(c);
              if (_rapor(n)) {
                st.go('stock');
              } else if (n is! StockNotification) {
                st.go('maintenance');
              } else if (n.categoryName != null) {
                st.go('stock', cat: n.categoryName);
              }
            },
          ),
      ],
    ),
  );
}

import 'package:flutter/material.dart';

import 'state.dart';

class Alerts extends StatelessWidget {
  const Alerts({super.key});

  String _zaman(DateTime d) {
    final fark = DateTime.now().difference(d);
    if (fark.inMinutes < 1) return 'Az önce';
    if (fark.inHours < 1) return '${fark.inMinutes} dk önce';
    if (fark.inDays < 1) return '${fark.inHours} sa önce';
    if (fark.inDays < 7) return '${fark.inDays} gün önce';
    return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  }

  @override
  Widget build(BuildContext ctx) => SafeArea(
        child: ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c)),
      );

  Widget _icerik(BuildContext c) {
    final l = st.notifications;
    return ListView(
      padding: const EdgeInsets.all(20),
      shrinkWrap: true,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Bildirimler',
                style: Theme.of(c).textTheme.titleLarge,
              ),
            ),
            if (l.any((n) => !n.isRead))
              TextButton(
                onPressed: st.markAllNotificationsRead,
                child: const Text('Tümünü okundu yap'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (l.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Henüz bildirim yok.'),
          ),
        for (final n in l)
          ListTile(
            leading: Icon(
              n.resolved
                  ? Icons.check_circle_outline
                  : Icons.warning_amber_rounded,
              color: n.resolved ? Colors.green : Colors.redAccent,
            ),
            title: Text(
              n.title,
              style: TextStyle(
                fontWeight: n.isRead ? FontWeight.normal : FontWeight.w700,
              ),
            ),
            subtitle: Text('${n.message}\n${_zaman(n.createdAt)}'),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: n.isRead ? 'Okunmadı yap' : 'Okundu yap',
              icon: Icon(
                n.isRead
                    ? Icons.mark_email_unread_outlined
                    : Icons.mark_email_read_outlined,
                size: 20,
              ),
              onPressed: () => st.toggleNotificationRead(n),
            ),
            onTap: () {
              if (!n.isRead) st.toggleNotificationRead(n);
              Navigator.pop(c);
              if (n.categoryName != null) st.go('stock', cat: n.categoryName);
            },
          ),
      ],
    );
  }
}

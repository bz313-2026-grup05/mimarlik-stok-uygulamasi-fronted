import 'package:flutter/material.dart';

import 'anasayfa.dart';
import 'stoklar.dart';
import 'bakim.dart';
import 'calisanlar.dart';
import 'ayarlar.dart';
import 'bildirimler.dart';
import 'state.dart';

class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext ctx) =>
      ListenableBuilder(listenable: st, builder: (c, _) => _icerik(c));

  Widget _icerik(BuildContext c) {
    final tabs = st.tabs;
    if (!tabs.any((t) => t.$1 == st.tab)) st.tab = 'home';
    final i = tabs.indexWhere((t) => t.$1 == st.tab);
    final wide = MediaQuery.of(c).size.width >= 720;
    final cs = Theme.of(c).colorScheme;
    final body = switch (st.tab) {
      'stock' => const StockPage(),
      'maintenance' => const BakimPage(),
      'staff' => st.isAdmin ? const StaffPage() : const HomePage(),
      'settings' => const SettingsPage(),
      _ => const HomePage(),
    };
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFC8E65A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.eco, color: Color(0xFF1F4D3A)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${st.user!.name} • ${st.isAdmin ? 'Admin' : 'Çalışan'}',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  'MAK PEYZAJ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: cs.primary,
                  ),
                ),
              ],
            ),
          ),
          IconButton.outlined(
            onPressed: () => showModalBottomSheet(
              context: c,
              builder: (_) => const Alerts(),
            ),
            icon: Badge(
              isLabelVisible: st.badge && st.unreadCount > 0,
              label: Text('${st.unreadCount}'),
              child: const Icon(Icons.notifications_none),
            ),
          ),
        ],
      ),
    );
    final content = Column(
      children: [
        header,
        if (st.error != null) const ErrorBar(),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: body,
            ),
          ),
        ),
      ],
    );
    return Scaffold(
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: i,
                    labelType: NavigationRailLabelType.all,
                    onDestinationSelected: (x) => st.go(tabs[x].$1),
                    destinations: [
                      for (final t in tabs)
                        NavigationRailDestination(
                          icon: Icon(t.$3),
                          label: Text(t.$2),
                        ),
                    ],
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: i,
              onDestinationSelected: (x) => st.go(tabs[x].$1),
              destinations: [
                for (final t in tabs)
                  NavigationDestination(icon: Icon(t.$3), label: t.$2),
              ],
            ),
    );
  }
}

class ErrorBar extends StatelessWidget {
  const ErrorBar({super.key});
  @override
  Widget build(BuildContext c) => Container(
        margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
            const SizedBox(width: 8),
            Expanded(
                child: Text(st.error!, style: const TextStyle(fontSize: 13))),
            TextButton(
                onPressed: () => st.refresh(), child: const Text('Yenile')),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: st.clearError,
            ),
          ],
        ),
      );
}

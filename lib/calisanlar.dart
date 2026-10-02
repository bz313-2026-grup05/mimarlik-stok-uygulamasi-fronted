import 'package:flutter/material.dart';
import 'state.dart';
import 'tema.dart';

class StaffPage extends StatelessWidget {
  const StaffPage({super.key});

  @override
  Widget build(BuildContext c) {
    if (!st.isAdmin) return const Center(child: Text('Bu sayfaya erişim yetkiniz yok.'));
    return const BosSayfa('Çalışanlar', Icons.group_outlined);
  }
}

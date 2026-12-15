import 'package:flutter/material.dart';

enum Role { admin, worker }

class User {
  final String id, u, name;
  final Role role;
  User({required this.id, required this.u, required this.name, required this.role});

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: '${j['id']}',
        u: '${j['email'] ?? j['username']}', // e-posta adresi
        name: '${j['name']}',
        role: j['role'] == 'admin' ? Role.admin : Role.worker,
      );
}

class StockCategory {
  final String id, name;
  const StockCategory({required this.id, required this.name});

  factory StockCategory.fromJson(Map<String, dynamic> j) => StockCategory(id: '${j['id']}', name: '${j['name']}');
}

class Product {
  String id, name, cat;
  int qty, min;
  Product(this.id, this.name, this.cat, this.qty, this.min);

  bool get low => qty <= min;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        '${j['id']}',
        '${j['name']}',
        '${j['category']}',
        (j['quantity'] as num).toInt(),
        (j['minQuantity'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {'name': name, 'category': cat, 'quantity': qty, 'minQuantity': min};
}

enum JobStatus { planned, inProgress, done }

class MaintenanceJob {
  String id, site, task, assignee;
  DateTime when;
  JobStatus status;
  MaintenanceJob({required this.id, required this.site, required this.task, required this.assignee, required this.when, this.status = JobStatus.planned});

  static String statusToApi(JobStatus s) => switch (s) { JobStatus.planned => 'planned', JobStatus.inProgress => 'in_progress', JobStatus.done => 'done' };

  factory MaintenanceJob.fromJson(Map<String, dynamic> j) => MaintenanceJob(
        id: '${j['id']}',
        site: '${j['site']}',
        task: '${j['task']}',
        assignee: '${j['assignee']}',
        when: DateTime.parse('${j['scheduledAt']}').toLocal(),
        status: switch ('${j['status']}') { 'in_progress' => JobStatus.inProgress, 'done' => JobStatus.done, _ => JobStatus.planned },
      );

  Map<String, dynamic> toJson() => {'site': site, 'task': task, 'assignee': assignee, 'scheduledAt': when.toUtc().toIso8601String(), 'status': statusToApi(status)};
}

// Kategoriler artık sunucudan gelir: st.cats
const catColors = [Color(0xFF2D5A47), Color(0xFF8FAE4F), Color(0xFFD9B873), Color(0xFF6FA8B5),
  Color(0xFFB5654A), Color(0xFF8A6FA8), Color(0xFFCC8A3D), Color(0xFF4A6FA5), Color(0xFFC27A92), Color(0xFF7A7F45)];

/// Sıraya göre renk. Renkler bitince baştan başlar, kategori bulunamazsa (-1) gri döner.
Color catColor(int i) => i < 0 ? Colors.grey : catColors[i % catColors.length];

/// Bilinen kategorilerin simgesi, sonradan eklenenlerde genel simge.
IconData catIcon(String name) => switch (name) {
      'Ağaçlar' => Icons.park_outlined,
      'Çalılar' => Icons.grass,
      'Döşeme Taşları' => Icons.grid_view_rounded,
      'Sulama' => Icons.water_drop_outlined,
      _ => Icons.category_outlined,
    };

/// Türkçe I/İ harflerini doğru küçültür.
String kucukHarf(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

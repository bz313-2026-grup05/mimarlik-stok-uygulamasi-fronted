import 'dart:math';
import 'package:flutter/material.dart';

enum Role { admin, worker }

class User {
  final String id, u, name;
  final Role role;
  User({required this.id, required this.u, required this.name, required this.role});

  factory User.fromJson(Map<String, dynamic> j) {
    final rawRole = '${j['role'] ?? ''}'.toUpperCase();
    return User(
      id: '${j['id']}',
      u: '${j['email'] ?? j['username'] ?? ''}',
      name: '${j['fullName'] ?? j['name'] ?? ''}',
      role: rawRole == 'ADMIN' ? Role.admin : Role.worker,
    );
  }
}

class Product {
  String id, name, cat;
  int qty, min;
  int? categoryId;
  Product(this.id, this.name, this.cat, this.qty, this.min, {this.categoryId});

  bool get low => qty <= min;
  int get ci => max(0, cats.indexOf(cat));
  int ciOf(List<String> allCats) {
    final i = allCats.indexOf(cat);
    return i >= 0 ? i : ci;
  }

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        '${j['id']}',
        '${j['name']}',
        '${j['categoryName'] ?? j['category'] ?? ''}',
        ((j['quantity'] as num?) ?? 0).round(),
        ((j['minStockLevel'] ?? j['minQuantity'] ?? 0) as num).round(),
        categoryId: (j['categoryId'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {'name': name, 'category': cat, 'quantity': qty, 'minQuantity': min};
}

enum JobStatus { planned, inProgress, done }

class MaintenanceJob {
  String id, site, task, assignee;
  String? assigneeId;
  DateTime when;
  JobStatus status;
  MaintenanceJob({
    required this.id,
    required this.site,
    required this.task,
    required this.assignee,
    this.assigneeId,
    required this.when,
    this.status = JobStatus.planned,
  });

  static String statusToApi(JobStatus s) => switch (s) {
        JobStatus.planned => 'PLANNED',
        JobStatus.inProgress => 'IN_PROGRESS',
        JobStatus.done => 'COMPLETED',
      };

  static JobStatus statusFromApi(String raw) => switch (raw.toUpperCase()) {
        'IN_PROGRESS' => JobStatus.inProgress,
        'COMPLETED' || 'DONE' => JobStatus.done,
        _ => JobStatus.planned,
      };

  factory MaintenanceJob.fromJson(Map<String, dynamic> j) {
    final rawWhen = '${j['scheduledDateTime'] ?? j['scheduledAt']}';
    final parsed = DateTime.parse(rawWhen);
    return MaintenanceJob(
      id: '${j['id']}',
      site: '${j['name'] ?? j['site'] ?? ''}',
      task: '${j['description'] ?? j['task'] ?? ''}',
      assignee: '${j['assignedUserFullName'] ?? j['assignedUserEmail'] ?? j['assignee'] ?? '-'}',
      assigneeId: j['assignedUserId'] == null ? null : '${j['assignedUserId']}',
      when: parsed.isUtc ? parsed.toLocal() : parsed,
      status: statusFromApi('${j['status'] ?? 'PLANNED'}'),
    );
  }

  Map<String, dynamic> toJson() => {
        'site': site,
        'task': task,
        'assignee': assignee,
        'scheduledAt': when.toUtc().toIso8601String(),
        'status': statusToApi(status),
      };
}

class UserSettings {
  final bool darkThemeEnabled;
  final double textScale;
  final bool criticalStockBadgeEnabled;

  const UserSettings({
    required this.darkThemeEnabled,
    required this.textScale,
    required this.criticalStockBadgeEnabled,
  });

  factory UserSettings.fromJson(Map<String, dynamic> j) => UserSettings(
        darkThemeEnabled: j['darkThemeEnabled'] == true,
        textScale: scaleFromApi('${j['fontSize'] ?? 'NORMAL'}'),
        criticalStockBadgeEnabled: j['criticalStockBadgeEnabled'] != false,
      );

  static double scaleFromApi(String raw) => switch (raw.toUpperCase()) {
        'SMALL' => 0.9,
        'LARGE' => 1.15,
        _ => 1.0,
      };

  static String scaleToApi(double scale) {
    if (scale <= 0.95) return 'SMALL';
    if (scale >= 1.08) return 'LARGE';
    return 'NORMAL';
  }
}

const cats = ['Ağaçlar', 'Çalılar', 'Döşeme Taşları', 'Sulama'];
const catColors = [Color(0xFF2D5A47), Color(0xFF8FAE4F), Color(0xFFD9B873), Color(0xFF6FA8B5)];
const catIcons = [Icons.park_outlined, Icons.grass, Icons.grid_view_rounded, Icons.water_drop_outlined];

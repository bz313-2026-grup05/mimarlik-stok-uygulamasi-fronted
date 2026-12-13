import 'dart:math';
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

class Product {
  String id, name, cat;
  int qty, min;
  Product(this.id, this.name, this.cat, this.qty, this.min);

  bool get low => qty <= min;
  int get ci => max(0, cats.indexOf(cat)); // kategori renk/simge sırası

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

const cats = ['Ağaçlar', 'Çalılar', 'Döşeme Taşları', 'Sulama'];
const catColors = [Color(0xFF2D5A47), Color(0xFF8FAE4F), Color(0xFFD9B873), Color(0xFF6FA8B5)];
const catIcons = [Icons.park_outlined, Icons.grass, Icons.grid_view_rounded, Icons.water_drop_outlined];

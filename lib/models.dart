import 'package:flutter/material.dart';

enum Role { admin, worker }

class User {
  final String u, name;
  String p;
  final Role role;
  User(this.u, this.p, this.name, this.role);
}

// Demo hesaplar: admin / admin123  |  calisan / 1234
final users = <User>[
  User('admin', 'admin123', 'Mert', Role.admin),
  User('calisan', '1234', 'Ali', Role.worker),
];

class Product {
  String id, name, cat;
  int qty, min;
  Product(this.id, this.name, this.cat, this.qty, this.min);
  bool get low => qty <= min;
}

const cats = ['Ağaçlar', 'Çalılar', 'Döşeme Taşları', 'Sulama'];
const catColors = [Color(0xFF2D5A47), Color(0xFF8FAE4F), Color(0xFFD9B873), Color(0xFF6FA8B5)];
const catIcons = [Icons.park_outlined, Icons.grass, Icons.grid_view_rounded, Icons.water_drop_outlined];

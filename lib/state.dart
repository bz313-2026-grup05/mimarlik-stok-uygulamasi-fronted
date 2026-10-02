import 'dart:math';
import 'package:flutter/material.dart';
import 'models.dart';

class AppState extends ChangeNotifier {
  User? user;
  ThemeMode mode = ThemeMode.light;
  String tab = 'home';
  String? filter;
  final items = <Product>[
    Product('1', 'Zeytin Ağacı', cats[0], 120, 20),
    Product('2', 'Çınar Fidanı', cats[0], 85, 15),
    Product('3', 'Selvi', cats[0], 3, 10),
    Product('4', 'Defne', cats[1], 140, 25),
    Product('5', 'Şimşir', cats[1], 6, 20),
    Product('6', 'Lavanta', cats[1], 90, 20),
    Product('7', 'Granit Küp Taş', cats[2], 70, 30),
    Product('8', 'Traverten Plaka', cats[2], 45, 20),
    Product('9', 'Damla Sulama Hortumu', cats[3], 60, 15),
    Product('10', 'Pop-up Sprinkler', cats[3], 4, 10),
  ];

  bool get isAdmin => user?.role == Role.admin;
  int get total => items.fold(0, (a, p) => a + p.qty);
  List<Product> get low => items.where((p) => p.low).toList();
  int catSum(String c) =>
      items.where((p) => p.cat == c).fold(0, (a, p) => a + p.qty);

  List<(String, String, IconData)> get tabs => [
        ('home', 'Ana Sayfa', Icons.dashboard_outlined),
        ('stock', 'Stoklar', Icons.inventory_2_outlined),
        if (isAdmin) ('report', 'Bakim', Icons.build),
        if (isAdmin) ('staff', 'Çalışanlar', Icons.group_outlined),
        ('settings', 'Ayarlar', Icons.settings_outlined),
      ];

  String? login(String u, String p) {
    final m = users.where((x) => x.u == u.trim() && x.p == p);
    if (m.isEmpty) return 'Kullanıcı adı veya şifre hatalı.';
    user = m.first;
    tab = 'home';
    notifyListeners();
    return null;
  }

  void logout() {
    user = null;
    filter = null;
    notifyListeners();
  }

  void go(String t, {String? cat}) {
    if ((t == 'report' || t == 'staff') && !isAdmin)
      return; // çalışan rapor sayfasına giremez
    tab = t;
    filter = cat;
    notifyListeners();
  }

  void setQty(Product p, int q) {
    p.qty = max(0, q);
    notifyListeners();
  }

  // Yalnızca admin ekleyebilir / silebilir / düzenleyebilir
  bool add(Product p) {
    if (!isAdmin) return false;
    items.add(p);
    notifyListeners();
    return true;
  }

  bool remove(Product p) {
    if (!isAdmin) return false;
    items.remove(p);
    notifyListeners();
    return true;
  }

  // Çalışan yönetimi (yalnızca admin)
  String? addUser(String name, String u, String p, Role r) {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (name.trim().isEmpty || u.trim().isEmpty)
      return 'Ad ve kullanıcı adı boş olamaz.';
    if (p.length < 4) return 'Şifre en az 4 karakter olmalı.';
    if (users.any((x) => x.u.toLowerCase() == u.trim().toLowerCase()))
      return 'Bu kullanıcı adı zaten kullanılıyor.';
    users.add(User(u.trim(), p, name.trim(), r));
    notifyListeners();
    return null;
  }

  String? setPassword(User t, String p) {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (p.length < 4) return 'Şifre en az 4 karakter olmalı.';
    t.p = p;
    notifyListeners();
    return null;
  }

  bool removeUser(User t) {
    if (!isAdmin || t == user) return false; // kendi hesabını silemez
    users.remove(t);
    notifyListeners();
    return true;
  }

  void edit() {
    if (isAdmin) notifyListeners();
  }

  // Ayarlar
  bool badge = true; // zil üzerindeki kritik stok rozeti
  double textScale = 1.0; // yazı boyutu
  int defaultMin = 10; // yeni ürünlerde varsayılan kritik seviye

  void setBadge(bool v) {
    badge = v;
    notifyListeners();
  }

  void setTextScale(double v) {
    textScale = v;
    notifyListeners();
  }

  void setDefaultMin(int v) {
    defaultMin = max(1, v);
    notifyListeners();
  }

  void setTheme(bool dark) {
    mode = dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }
}

final st = AppState();

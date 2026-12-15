import 'dart:math';
import 'package:flutter/material.dart';
import 'config.dart';
import 'models.dart';
import 'validators.dart';
import 'data/repository.dart';
import 'data/api_repository.dart';

class AppState extends ChangeNotifier {
  final Repository repo;
  AppState(this.repo);

  User? user;
  ThemeMode mode = ThemeMode.light;
  String tab = 'home';
  String? filter;
  String? error;
  bool loading = false;
  List<StockCategory> categories = [];
  List<Product> items = [];
  List<User> users = [];
  List<MaintenanceJob> jobs = [];

  bool get isAdmin => user?.role == Role.admin;
  List<String> get cats => [for (final k in categories) k.name];
  int catIndex(String c) => categories.indexWhere((k) => k.name == c);
  int get total => items.fold(0, (a, p) => a + p.qty);
  List<Product> get low => items.where((p) => p.low).toList();
  int catSum(String c) => items.where((p) => p.cat == c).fold(0, (a, p) => a + p.qty);

  List<(String, String, IconData)> get tabs => [
        ('home', 'Ana Sayfa', Icons.dashboard_outlined),
        ('stock', 'Stoklar', Icons.inventory_2_outlined),
        ('maintenance', 'Bakım', Icons.build_outlined), // çalışan da görür, sadece okur
        if (isAdmin) ('staff', 'Çalışanlar', Icons.group_outlined),
        ('settings', 'Ayarlar', Icons.settings_outlined),
      ];

  String _msg(Object e) {
    if (e is! ApiException) return 'Beklenmeyen bir hata oluştu.';
    if (e.status == 401 && user != null) {
      // Token geçersiz veya süresi dolmuş: giriş ekranına dön
      _temizle();
      error = 'Oturumunun süresi doldu. Tekrar giriş yap.';
      notifyListeners();
      return error!;
    }
    return e.message;
  }

  void _fail(Object e) {
    error = _msg(e);
    notifyListeners();
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  // ---- Oturum ----
  Future<String?> login(String u, String p) async {
    error = null;
    try {
      user = await repo.login(u.trim(), p);
    } catch (e) {
      return _msg(e);
    }
    tab = 'home';
    error = null;
    await refresh();
    return null;
  }

  Future<void> logout() async {
    try {
      await repo.logout();
    } catch (_) {}
    _temizle();
    notifyListeners();
  }

  void _temizle() {
    user = null;
    categories = [];
    items = [];
    users = [];
    jobs = [];
    filter = null;
    error = null;
  }

  /// Sunucudan tüm verileri yeniden çeker.
  Future<void> refresh() async {
    loading = true;
    notifyListeners();
    try {
      categories = await repo.categories();
      items = await repo.products();
      jobs = await repo.jobs();
      if (isAdmin) users = await repo.users();
      error = null;
    } catch (e) {
      error = _msg(e);
    }
    loading = false;
    notifyListeners();
  }

  void go(String t, {String? cat}) {
    if (t == 'staff' && !isAdmin) return; // çalışan giremez
    tab = t;
    filter = cat;
    notifyListeners();
  }

  // ---- Kategoriler (admin) ----
  Future<String?> addCategory(String name) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    final n = name.trim();
    if (n.isEmpty) return 'Kategori adı boş olamaz.';
    if (cats.any((k) => kucukHarf(k) == kucukHarf(n))) return 'Bu kategori zaten var.';
    try {
      categories.add(await repo.createCategory(n));
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  // ---- Stok ----
  Future<void> setQty(Product p, int q) async {
    final old = p.qty;
    p.qty = max(0, q);
    notifyListeners();
    try {
      await repo.setQuantity(p.id, p.qty);
    } catch (e) {
      p.qty = old;
      _fail(e);
    }
  }

  // Ekleme, silme ve düzenleme yalnızca admin (sunucu tarafında da kontrol edilmeli)
  Future<bool> add(Product p) async {
    if (!isAdmin) return false;
    try {
      items.add(await repo.createProduct(p));
      notifyListeners();
      return true;
    } catch (e) {
      _fail(e);
      return false;
    }
  }

  Future<bool> remove(Product p) async {
    if (!isAdmin) return false;
    try {
      await repo.deleteProduct(p.id);
      items.remove(p);
      notifyListeners();
      return true;
    } catch (e) {
      _fail(e);
      return false;
    }
  }

  Future<bool> edit(Product p) async {
    if (!isAdmin) return false;
    try {
      await repo.updateProduct(p);
      final i = items.indexWhere((x) => x.id == p.id);
      if (i >= 0) items[i] = p;
      notifyListeners();
      return true;
    } catch (e) {
      if (e is! ApiException || e.status != 401) await refresh(); // önce yenile, yoksa hata mesajını siler
      _fail(e);
      return false;
    }
  }

  // ---- Çalışanlar (admin) ----
  Future<String?> addUser(String name, String u, String p, Role r) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (name.trim().isEmpty) return 'Ad boş olamaz.';
    final mailErr = validateEmail(u);
    if (mailErr != null) return mailErr;
    if (p.length < 4) return 'Şifre en az 4 karakter olmalı.';
    if (users.any((x) => x.u.toLowerCase() == u.trim().toLowerCase())) return 'Bu e-posta adresi zaten kayıtlı.';
    try {
      users.add(await repo.createUser(name.trim(), u.trim(), p, r));
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<String?> setPassword(User t, String p) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (p.length < 4) return 'Şifre en az 4 karakter olmalı.';
    try {
      await repo.setPassword(t.id, p);
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<bool> removeUser(User t) async {
    if (!isAdmin || t.id == user?.id) return false; // kendi hesabını silemez
    try {
      await repo.deleteUser(t.id);
      users.remove(t);
      notifyListeners();
      return true;
    } catch (e) {
      _fail(e);
      return false;
    }
  }

  // ---- Bakım (admin) ----
  Future<String?> addJob(MaintenanceJob j) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (j.site.trim().isEmpty || j.task.trim().isEmpty) return 'Yer ve yapılacak iş boş olamaz.';
    final n = DateTime.now();
    if (j.when.isBefore(DateTime(n.year, n.month, n.day, n.hour, n.minute))) return 'Geçmiş bir tarih veya saat seçilemez.';
    try {
      jobs.add(await repo.createJob(j));
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<void> setJobStatus(MaintenanceJob j, JobStatus s) async {
    if (!isAdmin) return; // çalışan değişiklik yapamaz
    final old = j.status;
    j.status = s;
    notifyListeners();
    try {
      await repo.setJobStatus(j.id, s);
    } catch (e) {
      j.status = old;
      _fail(e);
    }
  }

  /// Sadece tamamlanmış bakım kayıtları silinebilir (admin).
  Future<bool> removeJob(MaintenanceJob j) async {
    if (!isAdmin || j.status != JobStatus.done) return false;
    try {
      await repo.deleteJob(j.id);
      jobs.remove(j);
      notifyListeners();
      return true;
    } catch (e) {
      _fail(e);
      return false;
    }
  }

  // ---- Ayarlar ----
  bool badge = true;
  double textScale = 1.0;
  int defaultMin = 10;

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

final st = AppState(ApiRepository(baseUrl));

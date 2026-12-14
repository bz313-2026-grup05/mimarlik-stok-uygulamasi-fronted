import 'dart:math';
import 'package:flutter/material.dart';
import 'config.dart';
import 'models.dart';
import 'validators.dart';
import 'data/repository.dart';
import 'data/mock_repository.dart';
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
  List<String> categories = List<String>.from(cats);
  List<Product> items = [];
  List<User> users = [];
  List<MaintenanceJob> jobs = [];

  bool get isAdmin => user?.role == Role.admin;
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

  String _msg(Object e) => e is ApiException ? e.message : 'Beklenmeyen bir hata oluştu.';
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
    user = null;
    categories = List<String>.from(cats);
    items = [];
    users = [];
    jobs = [];
    filter = null;
    error = null;
    notifyListeners();
  }

  /// Sunucudan tüm verileri yeniden çeker.
  Future<void> refresh() async {
    loading = true;
    notifyListeners();
    try {
      final fetchedCats = await repo.categories();
      items = await repo.products();
      final mergedCats = List<String>.from(fetchedCats);
      for (final p in items) {
        if (p.cat.isNotEmpty && !mergedCats.contains(p.cat)) {
          mergedCats.add(p.cat);
        }
      }
      categories = mergedCats;
      jobs = await repo.jobs();
      if (isAdmin) users = await repo.users();
      error = null;
    } catch (e) {
      error = _msg(e);
    }
    await _loadSettings();
    loading = false;
    notifyListeners();
  }

  /// Ayar senkronu ana veri yüklemesini bozmaz.
  Future<void> _loadSettings() async {
    try {
      final s = await repo.fetchUserSettings();
      if (s != null) {
        mode = s.darkThemeEnabled ? ThemeMode.dark : ThemeMode.light;
        textScale = s.textScale;
        badge = s.criticalStockBadgeEnabled;
      }
    } catch (e) {
      debugPrint('Kullanıcı ayarları alınamadı: $e');
    }
    if (isAdmin) {
      try {
        final d = await repo.fetchDefaultMinStock();
        if (d != null) defaultMin = max(1, d);
      } catch (e) {
        debugPrint('Varsayılan minimum stok alınamadı: $e');
      }
    }
  }

  void _sync(Future<void> Function() f) {
    if (user == null) return;
    f().catchError((Object e) => debugPrint('Ayar senkronu başarısız: $e'));
  }

  void go(String t, {String? cat}) {
    if (t == 'staff' && !isAdmin) return; // çalışan giremez
    tab = t;
    filter = cat;
    notifyListeners();
  }

  // ---- Kategoriler ----
  Future<bool> addCategory(String name) async {
    if (!isAdmin) throw ApiException('Bu işlem için yetkiniz yok.');
    final created = await repo.createCategory(name.trim());
    if (!categories.any((x) => x.toLowerCase() == created.toLowerCase())) {
      categories = [...categories, created];
    }
    notifyListeners();
    return true;
  }

  // ---- Stok ----
  Future<void> setQty(Product p, int q) async {
    final old = p.qty;
    final next = max(0, q);
    final delta = next - old;
    if (delta == 0) return;
    p.qty = next;
    notifyListeners();
    try {
      await repo.setQuantity(p.id, next, delta: delta);
    } catch (e) {
      p.qty = old;
      _fail(e);
    }
  }

  // Ekleme, silme ve düzenleme yalnızca admin (sunucu tarafında da kontrol edilmeli)
  Future<bool> add(Product p) async {
    if (!isAdmin) return false;
    try {
      final created = await repo.createProduct(p);
      items.add(created);
      if (created.cat.isNotEmpty && !categories.contains(created.cat)) {
        categories = [...categories, created.cat];
      }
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

  Future<void> edit(Product p) async {
    if (!isAdmin) return;
    try {
      await repo.updateProduct(p);
      notifyListeners();
    } catch (e) {
      _fail(e);
      await refresh();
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
    _sync(() => repo.updateUserSettings(criticalStockBadgeEnabled: v));
  }

  void setTextScale(double v) {
    textScale = v;
    notifyListeners();
    _sync(() => repo.updateUserSettings(fontSize: UserSettings.scaleToApi(v)));
  }

  void setDefaultMin(int v) {
    defaultMin = max(1, v);
    notifyListeners();
    final level = defaultMin;
    if (isAdmin) _sync(() => repo.updateDefaultMinStock(level));
  }

  void setTheme(bool dark) {
    mode = dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    _sync(() => repo.updateUserSettings(darkThemeEnabled: dark));
  }
}

AppState st = AppState(useMock ? MockRepository() : ApiRepository(baseUrl));

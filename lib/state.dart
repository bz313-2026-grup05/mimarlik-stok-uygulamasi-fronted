import 'dart:async';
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
  List<String> categories = [];
  List<Product> items = [];
  List<User> users = [];
  List<MaintenanceJob> jobs = [];
  List<StockNotification> notifications = [];
  int unreadCount = 0;
  DashboardSummary? dashboard;

  bool get isAdmin => user?.role == Role.admin;
  List<String> get cats => categories;
  int catIndex(String c) => categories.indexOf(c);
  int get total => items.fold(0, (a, p) => a + p.qty);
  List<Product> get low => items.where((p) => p.low).toList();
  int catSum(String c) =>
      items.where((p) => p.cat == c).fold(0, (a, p) => a + p.qty);

  /// Ana sayfadaki özet kartları için: sunucudaki gösterge paneli değeri varsa onu, yoksa yerel hesabı kullanır.
  int get activeProductCount => dashboard?.activeProductCount ?? items.length;
  int get criticalStockCount => dashboard?.criticalStockCount ?? low.length;

  List<(String, String, IconData)> get tabs => [
        ('home', 'Ana Sayfa', Icons.dashboard_outlined),
        ('stock', 'Stoklar', Icons.inventory_2_outlined),
        (
          'maintenance',
          'Bakım',
          Icons.build_outlined,
        ), // çalışan da görür, sadece okur
        if (isAdmin) ('staff', 'Çalışanlar', Icons.group_outlined),
        ('settings', 'Ayarlar', Icons.settings_outlined),
      ];

  String _msg(Object e) {
    if (e is! ApiException) return 'Beklenmeyen bir hata oluştu.';
    if (e.status == 401 && user != null) {
      // Token geçersiz veya süresi dolmuş: giriş ekranına dön, hatırlanan token'ı da temizle
      _temizle();
      unawaited(repo.logout());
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
  bool restoring =
      true; // "Beni hatırla" ile kaydedilmiş oturum denetlenirken true

  Future<String?> login(String u, String p, {bool rememberMe = false}) async {
    error = null;
    try {
      user = await repo.login(u.trim(), p, rememberMe: rememberMe);
    } catch (e) {
      return _msg(e);
    }
    tab = 'home';
    error = null;
    await refresh();
    return null;
  }

  /// Uygulama açılışında bir kez çağrılır: "Beni hatırla" ile kaydedilmiş token varsa
  /// denetler ve geçerliyse kullanıcıyı giriş ekranına uğratmadan içeri alır.
  Future<void> tryRestoreSession() async {
    try {
      final u = await repo.restoreSession();
      if (u != null) {
        user = u;
        tab = 'home';
        await refresh();
      }
    } catch (_) {
      // Sunucuya ulaşılamadıysa normal giriş ekranına düşülür.
    } finally {
      restoring = false;
      notifyListeners();
    }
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
    notifications = [];
    unreadCount = 0;
    dashboard = null;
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
    await _loadSettings();
    await _loadNotifications();
    try {
      dashboard = await repo.dashboardSummary();
    } catch (_) {}
    loading = false;
    notifyListeners();
  }

  /// Bildirimleri ve okunmamış sayısını çeker; başarısız olursa sessizce yoksayılır.
  Future<void> _loadNotifications() async {
    try {
      notifications = await repo.notifications();
      unreadCount = await repo.unreadNotificationCount();
    } catch (_) {}
  }

  /// Sunucudaki ayarları çeker; başarısız olursa yerel (varsayılan) değerler korunur.
  Future<void> _loadSettings() async {
    try {
      final s = await repo.fetchUserSettings();
      if (s != null) {
        mode = s.darkThemeEnabled ? ThemeMode.dark : ThemeMode.light;
        textScale = s.textScale;
        badge = s.criticalStockBadgeEnabled;
      }
    } catch (_) {}
    if (isAdmin) {
      try {
        final v = await repo.fetchDefaultMinStock();
        if (v != null) defaultMin = v;
      } catch (_) {}
    }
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
    if (cats.any((k) => kucukHarf(k) == kucukHarf(n)))
      return 'Bu kategori zaten var.';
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
    final target = max(0, q);
    final delta = target - old;
    if (delta == 0) return;
    p.qty = target;
    notifyListeners();
    try {
      await repo.setQuantity(
        p.id,
        target,
        delta: delta,
      ); // backend 'amount' bir hareket miktarıdır, hedef değer değil
    } catch (e) {
      p.qty = old;
      _fail(e);
    }
  }

  /// Ürünün hasar/fire kaydını oluşturur (admin ve çalışan kullanabilir); miktarı sunucudan güncel alır.
  Future<String?> reportDamage(
    Product p,
    num quantity,
    String? description,
  ) async {
    if (quantity <= 0) return 'Miktar sıfırdan büyük olmalı.';
    try {
      await repo.reportDamage(
        p.id,
        quantity,
        description?.trim().isEmpty == true ? null : description?.trim(),
      );
      await refresh();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  /// Ürüne ait stok hareket geçmişi (en yeni önce).
  Future<List<StockMovement>> movements(Product p) => repo.movements(p.id);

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
      if (e is! ApiException || e.status != 401)
        await refresh(); // önce yenile, yoksa hata mesajını siler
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
    if (users.any((x) => x.u.toLowerCase() == u.trim().toLowerCase()))
      return 'Bu e-posta adresi zaten kayıtlı.';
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
    if (j.site.trim().isEmpty || j.task.trim().isEmpty)
      return 'Yer ve yapılacak iş boş olamaz.';
    final n = DateTime.now();
    if (j.when.isBefore(DateTime(n.year, n.month, n.day, n.hour, n.minute)))
      return 'Geçmiş bir tarih veya saat seçilemez.';
    final gorevli = users.where((x) => x.name == j.assignee).toList();
    if (gorevli.isEmpty) return 'Görevli bulunamadı.';
    j.assigneeId = gorevli.first.id;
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

  /// Periyodik tekrarı durdurur; bir sonraki otomatik oluşturma yapılmaz (admin).
  Future<bool> stopJobPeriod(MaintenanceJob j) async {
    if (!isAdmin || j.period == JobPeriod.none) return false;
    final old = j.period;
    j.period = JobPeriod.none;
    notifyListeners();
    try {
      await repo.stopJobPeriod(j.id);
      return true;
    } catch (e) {
      j.period = old;
      _fail(e);
      return false;
    }
  }

  // ---- Bildirimler ----
  Future<void> toggleNotificationRead(StockNotification n) async {
    try {
      await repo.markNotificationRead(n.id, read: !n.isRead);
      await _loadNotifications();
      notifyListeners();
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await repo.markAllNotificationsRead();
      await _loadNotifications();
      notifyListeners();
    } catch (e) {
      _fail(e);
    }
  }

  // ---- Ayarlar ----
  bool badge = true;
  double textScale = 1.0;
  int defaultMin = 10;

  UserSettings get _currentSettings => UserSettings(
        darkThemeEnabled: mode == ThemeMode.dark,
        textScale: textScale,
        criticalStockBadgeEnabled: badge,
      );

  /// Değişikliği hemen yansıtır, ardından sunucuya kaydeder (hata olursa sessizce yoksayılır; ekran yine de güncel kalır).
  Future<void> _saveSettings() async {
    try {
      await repo.updateUserSettings(_currentSettings);
    } catch (_) {}
  }

  Future<void> setBadge(bool v) async {
    badge = v;
    notifyListeners();
    await _saveSettings();
  }

  Future<void> setTextScale(double v) async {
    textScale = v;
    notifyListeners();
    await _saveSettings();
  }

  Future<void> setDefaultMin(int v) async {
    if (!isAdmin) return;
    defaultMin = max(1, v);
    notifyListeners();
    try {
      await repo.updateDefaultMinStock(defaultMin);
    } catch (_) {}
  }

  Future<void> setTheme(bool dark) async {
    mode = dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    await _saveSettings();
  }
}

final st = AppState(ApiRepository(baseUrl));

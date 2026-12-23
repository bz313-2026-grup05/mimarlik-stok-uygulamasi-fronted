import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'arkaplan.dart';
import 'config.dart';
import 'models.dart';
import 'validators.dart';
import 'data/repository.dart';
import 'data/api_repository.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

class AppState extends ChangeNotifier {
  final Repository repo;
  final ArkaPlan? arkaPlan;
  AppState(this.repo, {this.arkaPlan});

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
  List<TaskNotification> taskNotifications = [];
  final Set<String> _duyurulan = {}; // ekranda bir kez duyurulmuş görev bildirimleri
  Timer? _bildirimTimer;
  DashboardSummary? dashboard;

  int get badgeCount =>
      (badge ? unreadCount : 0) +
      taskNotifications.where((n) => !n.isRead).length;

  /// Panelde gösterilecekler, en yeni önce: okunmuş olsa da son 5 bildirim ve tüm okunmamışlar.
  List<AppNotification> get panelNotifications {
    final l = <AppNotification>[...taskNotifications, ...notifications]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [
      for (var i = 0; i < l.length; i++)
        if (i < 5 || !l[i].isRead) l[i],
    ];
  }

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

  /// Kaydedilmiş oturum var ama sunucuya ulaşılamadı: tekrar deneme ekranı gösterilir.
  String? restoreError;

  Future<String?> login(String u, String p, {bool rememberMe = false}) async {
    error = null;
    try {
      user = await repo.login(u.trim(), p, rememberMe: rememberMe);
    } catch (e) {
      return _msg(e);
    }
    tab = 'home';
    error = null;
    // Token yalnızca "Beni hatırla" ile saklanır; arka plan denetimi onsuz çalışamaz.
    unawaited(rememberMe ? arkaPlan?.basla() : arkaPlan?.durdur());
    await refresh();
    return null;
  }

  /// Uygulama açılışında bir kez çağrılır: "Beni hatırla" ile kaydedilmiş token varsa
  /// denetler ve geçerliyse kullanıcıyı giriş ekranına uğratmadan içeri alır.
  Future<void> tryRestoreSession() async {
    restoring = true;
    restoreError = null;
    notifyListeners();
    try {
      final u = await repo.restoreSession();
      if (u != null) {
        user = u;
        tab = 'home';
        unawaited(arkaPlan?.basla());
        await refresh();
      }
    } catch (e) {
      restoreError = e is ApiException ? e.message : 'Oturum açılamadı.';
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  /// Tekrar deneme ekranından giriş ekranına geçer; kaydedilmiş oturum silinmez.
  void skipRestore() {
    restoreError = null;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await repo.logout();
    } catch (_) {}
    _temizle();
    notifyListeners();
  }

  void _temizle() {
    unawaited(arkaPlan?.durdur());
    user = null;
    categories = [];
    items = [];
    users = [];
    jobs = [];
    notifications = [];
    unreadCount = 0;
    taskNotifications = [];
    _duyurulan.clear();
    _bildirimTimer?.cancel();
    _bildirimTimer = null;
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
    await _loadTaskNotifications();
    if (user != null) {
      _bildirimTimer ??=
          Timer.periodic(const Duration(seconds: 30), (_) => _pollNotifications());
    }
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
      _duyurulduSay(notifications);
    } catch (_) {}
  }

  void _duyurulduSay(List<AppNotification> l) => unawaited(
      arkaPlan?.duyurulduSay([for (final n in l) if (!n.isRead) n.id]));

  /// Görev bildirimlerini çeker, yeni gelenleri ekranda duyurur. Yeni görev varsa true döner.
  Future<bool> _loadTaskNotifications() async {
    final kim = user?.id;
    try {
      final gelen = await repo.taskNotifications();
      if (kim == null || user?.id != kim) return false; // bu arada çıkış yapıldı
      taskNotifications = gelen;
      _duyurulduSay(gelen);
      final yeni = gelen.where((n) => !n.isRead && _duyurulan.add(n.id)).toList();
      if (yeni.isEmpty) return false;
      messengerKey.currentState?.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(yeni.length > 1
            ? '${yeni.length} yeni bildiriminiz var.'
            : yeni.first.isReport
                ? yeni.first.title // rapor uzun olabilir, ayrıntısı bildirim panelinde
                : '${yeni.first.title}: ${yeni.first.message}'),
      ));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _pollNotifications() async {
    final yeniGorev = await _loadTaskNotifications();
    if (user == null) return;
    await _loadNotifications();
    if (yeniGorev) {
      try {
        jobs = await repo.jobs();
      } catch (_) {}
    }
    if (user != null) notifyListeners();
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

  Future<String?> renameCategory(String name, String newName) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    final n = newName.trim();
    if (n.isEmpty) return 'Kategori adı boş olamaz.';
    if (n == name) return null;
    if (cats.any((k) => k != name && kucukHarf(k) == kucukHarf(n)))
      return 'Bu kategori zaten var.';
    try {
      await repo.renameCategory(name, n);
      if (filter == name) filter = n;
      await refresh(); // ürünlerdeki kategori adları da değişir
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<String?> deleteCategory(String name) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    try {
      await repo.deleteCategory(name);
      categories.remove(name);
      if (filter == name) filter = null;
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  // ---- Stok ----
  /// Adedi [q] yapar. Ekrandaki adet güncel değilse sunucu reddeder (409). Hata varsa mesajı döner.
  Future<String?> setQty(Product p, int q) =>
      _miktar(p, max(0, q) - p.qty, beklenen: p.qty);

  /// Stoktan [n] adet düşer. Düşüş göreli olduğundan ekrandaki adedin güncel olması gerekmez.
  Future<String?> decreaseQty(Product p, int n) => _miktar(p, -n);

  Future<String?> _miktar(Product p, int delta, {int? beklenen}) async {
    if (delta == 0) return null;
    try {
      p.qty = await repo.changeQuantity(p.id, delta, expectedQuantity: beklenen);
      dashboard = null; // özet kartları güncel yerel listeden hesaplansın
      notifyListeners();
      return null;
    } catch (e) {
      return _yenileVeMesaj(e);
    }
  }

  /// Sunucu isteği reddettiyse ekrandaki veri eski olabilir: listeyi yeniler, hata mesajını döner.
  Future<String> _yenileVeMesaj(Object e) async {
    final m = _msg(e);
    if (user != null && e is ApiException && e.status != null) await refresh();
    return m;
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

  /// [seenQty]: düzenleme başlarken görülen adet. Adet değiştirilmediyse sunucuya gönderilmez.
  Future<String?> edit(Product p, {required int seenQty}) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    try {
      final y = await repo.updateProduct(
        p,
        expectedQuantity: p.qty == seenQty ? null : seenQty,
      );
      final i = items.indexWhere((x) => x.id == p.id);
      if (i >= 0) items[i] = y;
      dashboard = null;
      notifyListeners();
      return null;
    } catch (e) {
      return _yenileVeMesaj(e);
    }
  }

  // ---- Çalışanlar (admin) ----
  Future<String?> addUser(String name, String u, String p, Role r) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (name.trim().isEmpty) return 'Ad boş olamaz.';
    final mailErr = validateEmail(u);
    if (mailErr != null) return mailErr;
    final sifreErr = validatePassword(p);
    if (sifreErr != null) return sifreErr;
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
    final sifreErr = validatePassword(p);
    if (sifreErr != null) return sifreErr;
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

  Future<String?> updateUser(User t, String name, String u, Role r) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (name.trim().isEmpty) return 'Ad boş olamaz.';
    final mail = u.trim();
    final mailErr = validateEmail(mail);
    if (mailErr != null) return mailErr;
    final kendisi = t.id == user?.id;
    if (kendisi && r != Role.admin) return 'Kendi yönetici yetkini kaldıramazsın.';
    try {
      final y = await repo.updateUser(t.id, name.trim(), mail, r);
      if (kendisi && y.u.toLowerCase() != t.u.toLowerCase()) {
        // Token e-posta adresine bağlıdır, adres değişince geçersiz olur.
        await logout();
        error = 'E-posta adresin değişti. Yeni adresinle tekrar giriş yap.';
        notifyListeners();
        return null;
      }
      if (kendisi) user = y;
      _kullaniciGuncelle(y);
      for (final j in jobs) {
        if (j.assigneeId == y.id) j.assignee = y.name;
      }
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  /// Pasif çalışan giriş yapamaz, geçmiş kayıtları korunur.
  Future<String?> setUserActive(User t, bool active) async {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (t.id == user?.id) return 'Kendi hesabını pasife alamazsın.';
    try {
      _kullaniciGuncelle(await repo.setUserActive(t.id, active));
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  void _kullaniciGuncelle(User y) {
    final i = users.indexWhere((x) => x.id == y.id);
    if (i >= 0) users[i] = y;
  }

  // ---- Bakım ----
  List<User> get activeUsers => users.where((x) => x.isActive).toList();

  /// Aynı adlı çalışanlar listede e-posta adresiyle ayırt edilir.
  String userLabel(User u) =>
      users.where((x) => x.name == u.name).length > 1 ? '${u.name} (${u.u})' : u.name;

  /// Yönetici her işin, çalışan yalnızca kendisine atanmış açık işin durumunu değiştirebilir.
  bool canChangeStatus(MaintenanceJob j) =>
      isAdmin || (j.assigneeId == user?.id && j.status != JobStatus.done);

  String? _isKontrol(MaintenanceJob j, {bool tarihKontrol = true}) {
    if (!isAdmin) return 'Bu işlem için yetkiniz yok.';
    if (j.site.trim().isEmpty || j.task.trim().isEmpty)
      return 'Yer ve yapılacak iş boş olamaz.';
    final n = DateTime.now();
    if (tarihKontrol &&
        j.when.isBefore(DateTime(n.year, n.month, n.day, n.hour, n.minute)))
      return 'Geçmiş bir tarih veya saat seçilemez.';
    if (!activeUsers.any((x) => x.id == j.assigneeId)) return 'Görevli seç.';
    return null;
  }

  Future<String?> addJob(MaintenanceJob j) async {
    final hata = _isKontrol(j);
    if (hata != null) return hata;
    try {
      jobs.add(await repo.createJob(j));
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  /// [eski] işi [yeni] bilgilerle değiştirir. Geciken işin tarihi değiştirilmeden de kaydedilebilir.
  Future<String?> updateJob(MaintenanceJob eski, MaintenanceJob yeni) async {
    if (eski.status == JobStatus.done) return 'Tamamlanmış iş düzenlenemez.';
    final hata = _isKontrol(yeni, tarihKontrol: yeni.when != eski.when);
    if (hata != null) return hata;
    try {
      final y = await repo.updateJob(yeni);
      final i = jobs.indexWhere((x) => x.id == y.id);
      if (i >= 0) jobs[i] = y;
      notifyListeners();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<void> setJobStatus(MaintenanceJob j, JobStatus s) async {
    if (!canChangeStatus(j) || j.status == s) return;
    final old = j.status;
    j.status = s;
    notifyListeners();
    try {
      await repo.setJobStatus(j.id, s);
    } catch (e) {
      j.status = old;
      _fail(e);
      return;
    }
    if (s != JobStatus.done) return;
    try {
      jobs = await repo.jobs(); // periyodik işin sunucuda oluşan sonraki tekrarı da gelsin
      notifyListeners();
    } catch (_) {}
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
  /// Panelde görüntülenen bildirimleri okundu yapar; rozet sayısı da güncellenir.
  Future<void> markNotificationsRead(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      await repo.markNotificationsRead(ids);
      await _loadNotifications();
      await _loadTaskNotifications();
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

final st = AppState(ApiRepository(baseUrl), arkaPlan: AndroidArkaPlan());

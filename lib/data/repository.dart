import '../models.dart';

/// Sunucudan gelen veya bağlantı sırasında oluşan, kullanıcıya gösterilebilir hata.
class ApiException implements Exception {
  final String message;
  final int? status; // HTTP durum kodu, sunucuya hiç ulaşılamadıysa null
  const ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Uygulamanın veri katmanından beklediği işlemler.
abstract class Repository {
  // Oturum
  Future<User> login(String email, String password, {bool rememberMe = false});
  Future<void> logout();

  /// "Beni hatırla" ile daha önce girilmişse, kaydedilmiş token'ı denetleyip
  /// geçerliyse oturumu geri yükler; yoksa veya geçersizse null döner.
  Future<User?> restoreSession();

  // Kategoriler (sadece adlar; id eşlemesi veri katmanı içinde tutulur)
  Future<List<String>> categories();
  Future<String> createCategory(String name);

  // Ürünler
  Future<List<Product>> products();
  Future<Product> createProduct(Product p);
  Future<void> updateProduct(Product p);

  /// [quantity]: yeni hedef miktar (yerel durum için). [delta]: sunucuya gönderilecek hareket miktarı (+/-).
  Future<void> setQuantity(String id, int quantity, {required int delta});
  Future<void> deleteProduct(String id);
  Future<List<StockMovement>> movements(String productId);
  Future<void> reportDamage(
      String productId, num quantity, String? description);

  // Çalışanlar
  Future<List<User>> users();
  Future<User> createUser(
      String name, String email, String password, Role role);
  Future<void> setPassword(String id, String password);
  Future<void> deleteUser(String id);

  // Bakım
  Future<List<MaintenanceJob>> jobs();
  Future<MaintenanceJob> createJob(MaintenanceJob j);
  Future<void> setJobStatus(String id, JobStatus s);
  Future<void> deleteJob(String id);
  Future<void> stopJobPeriod(String id);

  // Ayarlar
  Future<UserSettings?> fetchUserSettings();
  Future<void> updateUserSettings(UserSettings s);
  Future<int?> fetchDefaultMinStock();
  Future<void> updateDefaultMinStock(int v);

  // Bildirimler
  Future<List<StockNotification>> notifications({bool? unreadOnly});
  Future<int> unreadNotificationCount();
  Future<void> markNotificationRead(String id, {required bool read});
  Future<void> markAllNotificationsRead();

  // Gösterge paneli
  Future<DashboardSummary> dashboardSummary();
}

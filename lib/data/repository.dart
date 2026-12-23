import 'dart:typed_data';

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
  /// geçerliyse oturumu geri yükler; yoksa veya geçersizse (401) null döner.
  /// Sunucuya ulaşılamazsa token korunur ve [ApiException] fırlatılır.
  Future<User?> restoreSession();

  // Kategoriler (sadece adlar; id eşlemesi veri katmanı içinde tutulur)
  Future<List<String>> categories();
  Future<String> createCategory(String name);
  Future<void> renameCategory(String name, String newName);
  Future<void> deleteCategory(String name);

  // Ürünler
  Future<List<Product>> products();
  Future<Product> createProduct(Product p);

  /// [expectedQuantity]: kullanıcının ekranda gördüğü adet. Yalnızca adet değiştirildiyse verilir;
  /// verilmezse adet sunucuya hiç gönderilmez. Sunucudaki adet farklıysa 409 döner.
  Future<Product> updateProduct(Product p, {int? expectedQuantity});

  /// [delta] kadar stok hareketi (+/-) oluşturur ve sunucudaki yeni adedi döner.
  /// [expectedQuantity] verilirse sunucudaki adet farklı olduğunda 409 döner.
  Future<int> changeQuantity(String id, int delta, {int? expectedQuantity});
  Future<void> deleteProduct(String id);
  Future<List<StockMovement>> movements(String productId);
  Future<void> reportDamage(String productId, num quantity, String? description);

  // Çalışanlar
  Future<List<User>> users();
  Future<User> createUser(String name, String email, String password, Role role);
  Future<User> updateUser(String id, String name, String email, Role role);
  Future<User> setUserActive(String id, bool active);
  Future<void> setPassword(String id, String password);
  Future<void> deleteUser(String id);

  // Bakım
  Future<List<MaintenanceJob>> jobs();
  Future<MaintenanceJob> createJob(MaintenanceJob j);
  Future<MaintenanceJob> updateJob(MaintenanceJob j);
  Future<void> setJobStatus(String id, JobStatus s);
  Future<void> deleteJob(String id);
  Future<void> stopJobPeriod(String id);

  // Ayarlar
  Future<UserSettings?> fetchUserSettings();
  Future<void> updateUserSettings(UserSettings s);
  Future<int?> fetchDefaultMinStock();
  Future<void> updateDefaultMinStock(int v);

  /// Tüm veritabanının SQL yedeği (yalnızca yönetici).
  Future<Uint8List> backup();

  // Bildirimler
  /// Son [limit] bildirim ve okunmamışların tümü.
  Future<List<StockNotification>> notifications({int limit = 5});
  Future<int> unreadNotificationCount();
  Future<List<TaskNotification>> taskNotifications({int limit = 5});

  /// Görüntülenen bildirimleri okundu yapar (görev ve stok bildirimleri).
  Future<void> markNotificationsRead(List<String> ids);

  // Gösterge paneli
  Future<DashboardSummary> dashboardSummary();
}

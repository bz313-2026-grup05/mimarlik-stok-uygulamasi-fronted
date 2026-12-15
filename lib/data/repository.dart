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
  Future<User> login(String email, String password);
  Future<void> logout();

  // Kategoriler
  Future<List<StockCategory>> categories();
  Future<StockCategory> createCategory(String name);

  // Ürünler
  Future<List<Product>> products();
  Future<Product> createProduct(Product p);
  Future<void> updateProduct(Product p);
  Future<void> setQuantity(String id, int quantity);
  Future<void> deleteProduct(String id);

  // Çalışanlar
  Future<List<User>> users();
  Future<User> createUser(String name, String email, String password, Role role);
  Future<void> setPassword(String id, String password);
  Future<void> deleteUser(String id);

  // Bakım
  Future<List<MaintenanceJob>> jobs();
  Future<MaintenanceJob> createJob(MaintenanceJob j);
  Future<void> setJobStatus(String id, JobStatus s);
  Future<void> deleteJob(String id);
}

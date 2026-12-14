import '../models.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// Uygulamanın veriye eriştiği tek kapı.
/// Mock (sahte veri) ve gerçek API aynı arayüzü uygular, ekranlar farkı bilmez.
abstract class Repository {
  Future<User> login(String username, String password);
  Future<void> logout();

  Future<List<String>> categories();
  Future<String> createCategory(String name);

  Future<List<Product>> products();
  Future<Product> createProduct(Product p);
  Future<void> updateProduct(Product p);
  Future<void> deleteProduct(String id);
  Future<void> setQuantity(String id, int qty, {int? delta});

  Future<List<User>> users();
  Future<User> createUser(
      String name, String username, String password, Role role);
  Future<void> setPassword(String id, String password);
  Future<void> deleteUser(String id);

  Future<List<MaintenanceJob>> jobs();
  Future<MaintenanceJob> createJob(MaintenanceJob j);
  Future<void> setJobStatus(String id, JobStatus s);
  Future<void> deleteJob(String id);

  Future<UserSettings?> fetchUserSettings();
  Future<void> updateUserSettings({
    bool? darkThemeEnabled,
    String? fontSize,
    bool? criticalStockBadgeEnabled,
  });
  Future<int?> fetchDefaultMinStock();
  Future<void> updateDefaultMinStock(int level);
}

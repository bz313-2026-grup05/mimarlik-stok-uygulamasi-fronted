import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models.dart';
import 'repository.dart';

/// Gerçek REST API bağlantısı. Backend uç noktaları farklıysa SADECE bu dosyayı düzenle.
/// Beklenen uç noktalar için README_BACKEND.md dosyasına bak.
class ApiRepository implements Repository {
  final String base;
  String? _token;
  ApiRepository(this.base);

  Future<dynamic> _req(String method, String path, [Object? body]) async {
    final req = http.Request(method, Uri.parse('$base$path'));
    req.headers['Content-Type'] = 'application/json';
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (body != null) req.body = jsonEncode(body);
    http.Response r;
    try {
      r = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 15)));
    } on SocketException {
      throw ApiException('Sunucuya ulaşılamadı. İnternet veya adresi kontrol et.');
    } on TimeoutException {
      throw ApiException('Sunucu zaman aşımına uğradı.');
    }
    final text = utf8.decode(r.bodyBytes);
    if (r.statusCode >= 200 && r.statusCode < 300) return text.isEmpty ? null : jsonDecode(text);
    var msg = 'İşlem başarısız (${r.statusCode}).';
    if (r.statusCode == 401) msg = 'Oturum geçersiz veya bilgiler hatalı.';
    if (r.statusCode == 403) msg = 'Bu işlem için yetkiniz yok.';
    try {
      final j = jsonDecode(text);
      if (j is Map && j['message'] != null) msg = '${j['message']}';
    } catch (_) {}
    throw ApiException(msg);
  }

  List<Map<String, dynamic>> _list(dynamic d) => (d as List).cast<Map<String, dynamic>>();

  @override
  Future<User> login(String username, String password) async {
    final d = await _req('POST', '/auth/login', {'username': username, 'password': password});
    _token = '${d['token']}';
    return User.fromJson(d['user'] as Map<String, dynamic>);
  }

  @override
  Future<void> logout() async => _token = null;

  @override
  Future<List<Product>> products() async => _list(await _req('GET', '/products')).map(Product.fromJson).toList();

  @override
  Future<Product> createProduct(Product p) async => Product.fromJson(await _req('POST', '/products', p.toJson()));

  @override
  Future<void> updateProduct(Product p) => _req('PUT', '/products/${p.id}', p.toJson());

  @override
  Future<void> deleteProduct(String id) => _req('DELETE', '/products/$id');

  @override
  Future<void> setQuantity(String id, int qty) => _req('PATCH', '/products/$id/quantity', {'quantity': qty});

  @override
  Future<List<User>> users() async => _list(await _req('GET', '/users')).map(User.fromJson).toList();

  @override
  Future<User> createUser(String name, String username, String password, Role role) async =>
      User.fromJson(await _req('POST', '/users', {'name': name, 'username': username, 'password': password, 'role': role == Role.admin ? 'admin' : 'worker'}));

  @override
  Future<void> setPassword(String id, String password) => _req('PUT', '/users/$id/password', {'password': password});

  @override
  Future<void> deleteUser(String id) => _req('DELETE', '/users/$id');

  @override
  Future<List<MaintenanceJob>> jobs() async => _list(await _req('GET', '/maintenance')).map(MaintenanceJob.fromJson).toList();

  @override
  Future<MaintenanceJob> createJob(MaintenanceJob j) async => MaintenanceJob.fromJson(await _req('POST', '/maintenance', j.toJson()));

  @override
  Future<void> setJobStatus(String id, JobStatus s) => _req('PATCH', '/maintenance/$id/status', {'status': MaintenanceJob.statusToApi(s)});

  @override
  Future<void> deleteJob(String id) => _req('DELETE', '/maintenance/$id');
}

import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models.dart';
import 'repository.dart';

/// Gerçek sunucuyla konuşan veri katmanı. Uç noktalar değişirse sadece bu dosyaya dokun.
class ApiRepository implements Repository {
  final String baseUrl;
  final http.Client _client;
  String? _token;

  ApiRepository(this.baseUrl, {http.Client? client}) : _client = client ?? http.Client();

  static const _sure = Duration(seconds: 15);

  /// Tüm istekler buradan geçer: token ekler, JSON çözer, hataları ApiException'a çevirir.
  Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    req.headers['Accept'] = 'application/json';
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.body = jsonEncode(body);
    }

    final http.Response r;
    try {
      r = await _client.send(req).then(http.Response.fromStream).timeout(_sure);
    } on TimeoutException {
      throw const ApiException('Sunucu zamanında yanıt vermedi. Tekrar dene.');
    } catch (_) {
      throw const ApiException('Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.');
    }

    final ok = r.statusCode >= 200 && r.statusCode < 300;
    dynamic data;
    if (r.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(r.bodyBytes)); // Türkçe karakterler için utf8
      } on FormatException {
        if (ok) throw ApiException('Sunucudan beklenmeyen bir yanıt geldi.', r.statusCode);
      }
    }
    if (ok) return data;

    final m = data is Map ? data['message'] : null;
    throw ApiException(m is String && m.isNotEmpty ? m : _varsayilanMesaj(r.statusCode), r.statusCode);
  }

  String _varsayilanMesaj(int kod) => switch (kod) {
        401 => 'E-posta veya şifre hatalı.',
        403 => 'Bu işlem için yetkiniz yok.',
        404 => 'Kayıt bulunamadı.',
        409 => 'Bu kayıt zaten var.',
        >= 500 => 'Sunucuda bir hata oluştu. Daha sonra tekrar dene.',
        _ => 'İşlem yapılamadı (kod $kod).',
      };

  Future<List<T>> _liste<T>(String path, T Function(Map<String, dynamic>) f) async {
    final d = await _send('GET', path) as List;
    return [for (final e in d) f(e as Map<String, dynamic>)];
  }

  String _id(String id) => Uri.encodeComponent(id);

  // ---- Oturum ----
  @override
  Future<User> login(String email, String password) async {
    _token = null; // eski token giriş isteğine eklenmesin
    final d = await _send('POST', '/auth/login', {'email': email, 'password': password}) as Map<String, dynamic>;
    final u = User.fromJson(d['user'] as Map<String, dynamic>);
    _token = d['token'] as String;
    return u;
  }

  @override
  Future<void> logout() async {
    try {
      await _send('POST', '/auth/logout');
    } finally {
      _token = null;
    }
  }

  // ---- Kategoriler ----
  @override
  Future<List<StockCategory>> categories() => _liste('/categories', StockCategory.fromJson);

  @override
  Future<StockCategory> createCategory(String name) async =>
      StockCategory.fromJson(await _send('POST', '/categories', {'name': name}) as Map<String, dynamic>);

  // ---- Ürünler ----
  @override
  Future<List<Product>> products() => _liste('/products', Product.fromJson);

  @override
  Future<Product> createProduct(Product p) async =>
      Product.fromJson(await _send('POST', '/products', p.toJson()) as Map<String, dynamic>);

  @override
  Future<void> updateProduct(Product p) => _send('PUT', '/products/${_id(p.id)}', p.toJson());

  @override
  Future<void> setQuantity(String id, int quantity) => _send('PATCH', '/products/${_id(id)}/quantity', {'quantity': quantity});

  @override
  Future<void> deleteProduct(String id) => _send('DELETE', '/products/${_id(id)}');

  // ---- Çalışanlar ----
  @override
  Future<List<User>> users() => _liste('/users', User.fromJson);

  @override
  Future<User> createUser(String name, String email, String password, Role role) async => User.fromJson(
      await _send('POST', '/users', {'name': name, 'email': email, 'password': password, 'role': role.name}) as Map<String, dynamic>);

  @override
  Future<void> setPassword(String id, String password) => _send('PUT', '/users/${_id(id)}/password', {'password': password});

  @override
  Future<void> deleteUser(String id) => _send('DELETE', '/users/${_id(id)}');

  // ---- Bakım ----
  @override
  Future<List<MaintenanceJob>> jobs() => _liste('/jobs', MaintenanceJob.fromJson);

  @override
  Future<MaintenanceJob> createJob(MaintenanceJob j) async =>
      MaintenanceJob.fromJson(await _send('POST', '/jobs', j.toJson()) as Map<String, dynamic>);

  @override
  Future<void> setJobStatus(String id, JobStatus s) =>
      _send('PATCH', '/jobs/${_id(id)}/status', {'status': MaintenanceJob.statusToApi(s)});

  @override
  Future<void> deleteJob(String id) => _send('DELETE', '/jobs/${_id(id)}');
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models.dart';
import 'repository.dart';

/// Gerçek REST API bağlantısı (peyzaj-takip-server Spring Boot backend ile tam uyumlu).
/// Beklenen uç noktalar için README_BACKEND.md dosyasına bak.
class ApiRepository implements Repository {
  final String base;
  final http.Client _client;
  String? _token;
  final Map<String, int> _categoryIds = {};
  final Map<String, int> _productQuantities = {};

  ApiRepository(this.base, {http.Client? client}) : _client = client ?? http.Client();

  Future<dynamic> _req(String method, String path, [Object? body]) async {
    final req = http.Request(method, Uri.parse('$base$path'));
    req.headers['Content-Type'] = 'application/json';
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (body != null) req.body = jsonEncode(body);
    http.Response r;
    try {
      r = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 15)));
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
      if (j is Map) {
        final ve = j['validationErrors'];
        if (ve is Map && ve.isNotEmpty) {
          msg = '${ve.values.first}';
        } else if (j['message'] != null && '${j['message']}'.isNotEmpty) {
          msg = '${j['message']}';
        }
      }
    } catch (_) {}
    throw ApiException(msg);
  }

  List<Map<String, dynamic>> _list(dynamic d) => (d as List).cast<Map<String, dynamic>>();

  String _localIso(DateTime dt) {
    final l = dt.toLocal();
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${l.year.toString().padLeft(4, '0')}-${p2(l.month)}-${p2(l.day)}T${p2(l.hour)}:${p2(l.minute)}:${p2(l.second)}';
  }

  Future<int> _resolveCategoryId(String name, {int? fallbackId}) async {
    if (fallbackId != null) return fallbackId;
    var id = _categoryIds[name] ?? _categoryIds[name.toLowerCase()];
    if (id == null) {
      await categories();
      id = _categoryIds[name] ?? _categoryIds[name.toLowerCase()];
    }
    if (id == null) throw ApiException('Kategori bulunamadı: $name');
    return id;
  }

  @override
  Future<User> login(String username, String password) async {
    final d = await _req('POST', '/auth/login', {'email': username, 'password': password});
    _token = '${d['token']}';
    return User.fromJson(d['user'] as Map<String, dynamic>);
  }

  @override
  Future<void> logout() async {
    _token = null;
    _categoryIds.clear();
    _productQuantities.clear();
  }

  @override
  Future<List<String>> categories() async {
    final rows = _list(await _req('GET', '/categories?active=true'));
    _categoryIds.clear();
    final names = <String>[];
    for (final row in rows) {
      final name = '${row['name']}';
      final id = (row['id'] as num?)?.toInt();
      if (id != null) {
        _categoryIds[name] = id;
        _categoryIds[name.toLowerCase()] = id;
      }
      names.add(name);
    }
    return names;
  }

  @override
  Future<String> createCategory(String name) async {
    final row = await _req('POST', '/categories', {'name': name.trim()}) as Map<String, dynamic>;
    final createdName = '${row['name']}';
    final id = (row['id'] as num?)?.toInt();
    if (id != null) {
      _categoryIds[createdName] = id;
      _categoryIds[createdName.toLowerCase()] = id;
    }
    return createdName;
  }

  @override
  Future<List<Product>> products() async {
    final list = _list(await _req('GET', '/stocks?active=true')).map(Product.fromJson).toList();
    _productQuantities.clear();
    for (final p in list) {
      _productQuantities[p.id] = p.qty;
      if (p.categoryId != null && p.cat.isNotEmpty) {
        _categoryIds[p.cat] = p.categoryId!;
        _categoryIds[p.cat.toLowerCase()] = p.categoryId!;
      }
    }
    return list;
  }

  @override
  Future<Product> createProduct(Product p) async {
    final catId = await _resolveCategoryId(p.cat, fallbackId: p.categoryId);
    final created = Product.fromJson(await _req('POST', '/stocks', {
      'name': p.name,
      'categoryId': catId,
      'quantity': p.qty,
      'minStockLevel': p.min,
      'isActive': true,
    }) as Map<String, dynamic>);
    _productQuantities[created.id] = created.qty;
    return created;
  }

  @override
  Future<void> updateProduct(Product p) async {
    final catId = await _resolveCategoryId(p.cat, fallbackId: p.categoryId);
    final updated = Product.fromJson(await _req('PUT', '/stocks/${p.id}', {
      'name': p.name,
      'categoryId': catId,
      'quantity': p.qty,
      'minStockLevel': p.min,
      'isActive': true,
    }) as Map<String, dynamic>);
    p.categoryId = updated.categoryId;
    _productQuantities[p.id] = updated.qty;
  }

  @override
  Future<void> deleteProduct(String id) async {
    await _req('DELETE', '/stocks/$id');
    _productQuantities.remove(id);
  }

  @override
  Future<void> setQuantity(String id, int qty, {int? delta}) async {
    final diff = delta ?? (qty - (_productQuantities[id] ?? qty));
    if (diff == 0) return;
    final res = await _req('PATCH', '/stocks/$id/quantity', {'amount': diff});
    if (res is Map<String, dynamic> && res['quantity'] is num) {
      _productQuantities[id] = (res['quantity'] as num).round();
    } else {
      _productQuantities[id] = qty;
    }
  }

  @override
  Future<List<User>> users() async => _list(await _req('GET', '/users')).map(User.fromJson).toList();

  @override
  Future<User> createUser(String name, String username, String password, Role role) async =>
      User.fromJson(await _req('POST', '/users', {
        'fullName': name,
        'email': username,
        'password': password,
        'role': role == Role.admin ? 'ADMIN' : 'STAFF',
      }) as Map<String, dynamic>);

  @override
  Future<void> setPassword(String id, String password) =>
      _req('PUT', '/users/$id/password', {'password': password});

  @override
  Future<void> deleteUser(String id) => _req('DELETE', '/users/$id');

  @override
  Future<List<MaintenanceJob>> jobs() async =>
      _list(await _req('GET', '/projects')).map(MaintenanceJob.fromJson).toList();

  @override
  Future<MaintenanceJob> createJob(MaintenanceJob j) async {
    final assignedId = int.tryParse(j.assigneeId ?? '');
    if (assignedId == null) {
      throw ApiException('Görevli çalışan seçilmelidir.');
    }
    return MaintenanceJob.fromJson(await _req('POST', '/projects', {
      'name': j.site,
      'description': j.task,
      'scheduledDateTime': _localIso(j.when),
      'status': MaintenanceJob.statusToApi(j.status),
      'assignedUserId': assignedId,
    }) as Map<String, dynamic>);
  }

  @override
  Future<void> setJobStatus(String id, JobStatus s) =>
      _req('PATCH', '/projects/$id/status?status=${MaintenanceJob.statusToApi(s)}');

  @override
  Future<void> deleteJob(String id) => _req('DELETE', '/projects/$id');

  @override
  Future<UserSettings?> fetchUserSettings() async {
    final d = await _req('GET', '/settings/me');
    if (d is Map<String, dynamic>) return UserSettings.fromJson(d);
    return null;
  }

  @override
  Future<void> updateUserSettings({
    bool? darkThemeEnabled,
    String? fontSize,
    bool? criticalStockBadgeEnabled,
  }) async {
    final body = <String, dynamic>{};
    if (darkThemeEnabled != null) body['darkThemeEnabled'] = darkThemeEnabled;
    if (fontSize != null) body['fontSize'] = fontSize;
    if (criticalStockBadgeEnabled != null) body['criticalStockBadgeEnabled'] = criticalStockBadgeEnabled;
    if (body.isEmpty) return;
    await _req('PATCH', '/settings/me', body);
  }

  @override
  Future<int?> fetchDefaultMinStock() async {
    final d = await _req('GET', '/settings/stock-defaults');
    if (d is Map<String, dynamic> && d['defaultMinStockLevel'] is num) {
      return (d['defaultMinStockLevel'] as num).toInt();
    }
    return null;
  }

  @override
  Future<void> updateDefaultMinStock(int level) =>
      _req('PATCH', '/settings/stock-defaults', {'defaultMinStockLevel': level});
}

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models.dart';
import 'repository.dart';

/// Gerçek sunucuyla konuşan veri katmanı. Uç noktalar değişirse sadece bu dosyaya dokun.
class ApiRepository implements Repository {
  final String baseUrl;
  final http.Client _client;
  String? _token;

  static const _tokenKey = 'remembered_token';

  ApiRepository(this.baseUrl, {http.Client? client}) : _client = client ?? http.Client();

  static const _sure = Duration(seconds: 15);
  static const _yedekSuresi = Duration(minutes: 4);

  /// Render'ın ücretsiz planı 15 dakika istek gelmezse sunucuyu uyutur; uyanması 2-3 dakika sürebilir.
  /// Bu yüzden bir süredir yanıt alınmadıysa daha uzun beklenir.
  static const _uyanmaSuresi = Duration(minutes: 4);
  DateTime? _sonYanit;

  Duration get _beklemeSuresi {
    final son = _sonYanit;
    return son != null && DateTime.now().difference(son) < const Duration(minutes: 10)
        ? _sure
        : _uyanmaSuresi;
  }

  /// Tüm istekler buradan geçer: token ekler, JSON çözer, hataları ApiException'a çevirir.
  Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final r = await _gonder(method, path, body: body);
    if (r.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(r.bodyBytes)); // Türkçe karakterler için utf8
    } on FormatException {
      throw ApiException('Sunucudan beklenmeyen bir yanıt geldi.', r.statusCode);
    }
  }

  /// Başarılı yanıtı ham olarak döner, hataları ApiException'a çevirir.
  Future<http.Response> _gonder(String method, String path,
      {Map<String, dynamic>? body, Duration? sure}) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    req.headers['Accept'] = 'application/json';
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.body = jsonEncode(body);
    }

    final http.Response r;
    try {
      r = await _client.send(req).then(http.Response.fromStream).timeout(sure ?? _beklemeSuresi);
      if (r.statusCode < 500) _sonYanit = DateTime.now();
    } on TimeoutException {
      throw const ApiException('Sunucu zamanında yanıt vermedi. Tekrar dene.');
    } catch (_) {
      throw const ApiException('Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.');
    }

    if (r.statusCode >= 200 && r.statusCode < 300) return r;
    dynamic data;
    if (r.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(r.bodyBytes));
      } on FormatException {
        // JSON olmayan hata gövdesi: durum koduna göre varsayılan mesaj gösterilir.
      }
    }

    // Alan bazlı doğrulama hataları genel "doğrulama başarısız" mesajından daha açıklayıcıdır.
    final alanlar = data is Map ? data['validationErrors'] : null;
    final m = alanlar is Map && alanlar.isNotEmpty
        ? alanlar.values.join('\n')
        : (data is Map ? data['message'] : null);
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

  /// Kategori adı -> backend id eşlemesi. categories()/createCategory() çağrıldıkça doldurulur;
  /// ürün ekleme/düzenleme sırasında categoryId göndermek için kullanılır.
  final Map<String, int> _catIds = {};
  final Map<String, String?> _catAciklama = {}; // ad değişirken açıklama silinmesin

  Future<int> _categoryId(String name) async {
    if (!_catIds.containsKey(name)) await categories(); // önbelleği tazele
    final id = _catIds[name];
    if (id == null) throw ApiException('Kategori bulunamadı: $name');
    return id;
  }

  @override
  Future<Uint8List> backup() async =>
      (await _gonder('GET', '/backup', sure: _yedekSuresi)).bodyBytes;

  // ---- Oturum ----
  @override
  Future<User> login(String email, String password, {bool rememberMe = false}) async {
    _token = null; // eski token giriş isteğine eklenmesin
    final d = await _send('POST', '/auth/login', {'email': email, 'password': password, 'rememberMe': rememberMe}) as Map<String, dynamic>;
    final u = User.fromJson(d['user'] as Map<String, dynamic>);
    _token = d['token'] as String;
    final prefs = await SharedPreferences.getInstance();
    if (rememberMe) {
      await prefs.setString(_tokenKey, _token!);
    } else {
      await prefs.remove(_tokenKey);
    }
    return u;
  }

  @override
  Future<void> logout() async {
    // Backend'de ayrı bir /auth/logout uç noktası yok; oturum yalnızca istemci tarafında (token) tutulur.
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  @override
  Future<User?> restoreSession() async {
    if (!await loadRememberedToken()) return null;
    try {
      final d = await _send('GET', '/settings/account') as Map<String, dynamic>;
      return User.fromJson(d);
    } on ApiException catch (e) {
      _token = null;
      if (e.status != 401) rethrow; // bağlantı/sunucu sorunu: token hâlâ geçerli olabilir
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      return null;
    }
  }

  /// Kaydedilmiş token'ı sunucuya sormadan yükler (arka plan görevi de kullanır). Token yoksa false.
  Future<bool> loadRememberedToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // arka plan ayrı bir isolate'tir, önbelleği eski olabilir
    _token = prefs.getString(_tokenKey);
    return _token != null;
  }

  // ---- Kategoriler ----
  @override
  Future<List<String>> categories() async {
    final d = await _send('GET', '/categories') as List;
    _catIds.clear();
    _catAciklama.clear();
    final names = <String>[];
    for (final e in d) {
      final m = e as Map<String, dynamic>;
      final name = '${m['name']}';
      final id = m['id'];
      if (id is num) _catIds[name] = id.toInt();
      _catAciklama[name] = m['description'] as String?;
      names.add(name);
    }
    return names;
  }

  @override
  Future<String> createCategory(String name) async {
    final d = await _send('POST', '/categories', {'name': name}) as Map<String, dynamic>;
    final created = '${d['name']}';
    final id = d['id'];
    if (id is num) _catIds[created] = id.toInt();
    return created;
  }

  @override
  Future<void> renameCategory(String name, String newName) async =>
      _send('PUT', '/categories/${await _categoryId(name)}', {'name': newName, 'description': _catAciklama[name]});

  @override
  Future<void> deleteCategory(String name) async => _send('DELETE', '/categories/${await _categoryId(name)}');

  // ---- Ürünler (stoklar) ----
  @override
  Future<List<Product>> products() => _liste('/stocks', Product.fromJson);

  @override
  Future<Product> createProduct(Product p) async {
    final categoryId = await _categoryId(p.cat);
    final body = {'name': p.name, 'categoryId': categoryId, 'quantity': p.qty, 'minStockLevel': p.min};
    return Product.fromJson(await _send('POST', '/stocks', body) as Map<String, dynamic>);
  }

  @override
  Future<Product> updateProduct(Product p, {int? expectedQuantity}) async {
    final body = {
      'name': p.name,
      'categoryId': await _categoryId(p.cat),
      'minStockLevel': p.min,
      if (expectedQuantity != null) ...{'quantity': p.qty, 'expectedQuantity': expectedQuantity},
    };
    return Product.fromJson(await _send('PUT', '/stocks/${_id(p.id)}', body) as Map<String, dynamic>);
  }

  @override
  Future<int> changeQuantity(String id, int delta, {int? expectedQuantity}) async {
    final d = await _send('PATCH', '/stocks/${_id(id)}/quantity', {
      'amount': delta,
      if (expectedQuantity != null) 'expectedQuantity': expectedQuantity,
    }) as Map<String, dynamic>;
    return (d['quantity'] as num).toInt();
  }

  @override
  Future<void> deleteProduct(String id) => _send('DELETE', '/stocks/${_id(id)}');

  @override
  Future<List<StockMovement>> movements(String productId) => _liste('/stocks/${_id(productId)}/movements', StockMovement.fromJson);

  @override
  Future<void> reportDamage(String productId, num quantity, String? description) => _send('POST', '/v1/stock-logs/damage', {
        'productTypeId': int.tryParse(productId),
        'quantity': quantity,
        'description': description,
      });

  // ---- Çalışanlar ----
  @override
  Future<List<User>> users() => _liste('/users', User.fromJson);

  @override
  Future<User> createUser(String name, String email, String password, Role role) async => User.fromJson(
      await _send('POST', '/users', {'fullName': name, 'email': email, 'password': password, 'role': role.api}) as Map<String, dynamic>);

  @override
  Future<User> updateUser(String id, String name, String email, Role role) async => User.fromJson(
      await _send('PUT', '/users/${_id(id)}', {'fullName': name, 'email': email, 'role': role.api}) as Map<String, dynamic>);

  @override
  Future<User> setUserActive(String id, bool active) async =>
      User.fromJson(await _send('PATCH', '/users/${_id(id)}/active?active=$active') as Map<String, dynamic>);

  @override
  Future<void> setPassword(String id, String password) => _send('PUT', '/users/${_id(id)}/password', {'password': password});

  @override
  Future<void> deleteUser(String id) => _send('DELETE', '/users/${_id(id)}');

  // ---- Bakım (projeler) ----
  @override
  Future<List<MaintenanceJob>> jobs() => _liste('/projects', MaintenanceJob.fromJson);

  @override
  Future<MaintenanceJob> createJob(MaintenanceJob j) async =>
      MaintenanceJob.fromJson(await _send('POST', '/projects', j.toJson()) as Map<String, dynamic>);

  @override
  Future<MaintenanceJob> updateJob(MaintenanceJob j) async =>
      MaintenanceJob.fromJson(await _send('PUT', '/projects/${_id(j.id)}', j.toJson()) as Map<String, dynamic>);

  /// Durum, gövdede değil sorgu parametresinde gönderilir (backend sözleşmesi).
  @override
  Future<void> setJobStatus(String id, JobStatus s) =>
      _send('PATCH', '/projects/${_id(id)}/status?status=${MaintenanceJob.statusToApi(s)}');

  @override
  Future<void> deleteJob(String id) => _send('DELETE', '/projects/${_id(id)}');

  @override
  Future<void> stopJobPeriod(String id) => _send('PATCH', '/projects/${_id(id)}/stop-period');

  // ---- Ayarlar ----
  @override
  Future<UserSettings?> fetchUserSettings() async =>
      UserSettings.fromJson(await _send('GET', '/settings/me') as Map<String, dynamic>);

  @override
  Future<void> updateUserSettings(UserSettings s) => _send('PATCH', '/settings/me', {
        'darkThemeEnabled': s.darkThemeEnabled,
        'fontSize': UserSettings.fontSizeFromScale(s.textScale),
        'criticalStockBadgeEnabled': s.criticalStockBadgeEnabled,
      });

  @override
  Future<int?> fetchDefaultMinStock() async {
    final d = await _send('GET', '/settings/stock-defaults') as Map<String, dynamic>;
    final v = d['defaultMinStockLevel'];
    return v is num ? v.toInt() : null;
  }

  @override
  Future<void> updateDefaultMinStock(int v) => _send('PATCH', '/settings/stock-defaults', {'defaultMinStockLevel': v});

  // ---- Bildirimler ----
  @override
  Future<List<StockNotification>> notifications({int limit = 5}) =>
      _liste('/stock-notifications?limit=$limit', StockNotification.fromJson);

  @override
  Future<int> unreadNotificationCount() async {
    final d = await _send('GET', '/stock-notifications/unread-count') as Map<String, dynamic>;
    final v = d['unreadCount'];
    return v is num ? v.toInt() : 0;
  }

  @override
  Future<List<TaskNotification>> taskNotifications({int limit = 5}) =>
      _liste('/notifications?limit=$limit', TaskNotification.fromJson);

  @override
  Future<void> markNotificationsRead(List<String> ids) =>
      _send('PATCH', '/notifications/read?ids=${ids.map(_id).join(',')}');

  // ---- Gösterge paneli ----
  @override
  Future<DashboardSummary> dashboardSummary() async =>
      DashboardSummary.fromJson(await _send('GET', '/v1/dashboard/summary') as Map<String, dynamic>);
}

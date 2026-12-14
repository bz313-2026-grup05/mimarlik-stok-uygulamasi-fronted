import '../models.dart';
import 'repository.dart';

/// Backend yokken kullanılan bellek içi sahte veri. Demo: admin@makpeyzaj.com / admin123, calisan@makpeyzaj.com / 1234
class MockRepository implements Repository {
  final Duration delay;
  MockRepository({this.delay = const Duration(milliseconds: 250)});

  final _pass = <String, String>{
    'admin@makpeyzaj.com': 'admin123',
    'calisan@makpeyzaj.com': '1234',
    'zeynep@makpeyzaj.com': '1234',
  };
  final _categories = List<String>.from(cats);
  final _users = <User>[
    User(id: '1', u: 'admin@makpeyzaj.com', name: 'Mert', role: Role.admin),
    User(id: '2', u: 'calisan@makpeyzaj.com', name: 'Ali', role: Role.worker),
    User(id: '3', u: 'zeynep@makpeyzaj.com', name: 'Zeynep', role: Role.worker),
  ];
  final _products = <Product>[
    Product('1', 'Zeytin Ağacı', cats[0], 120, 20),
    Product('2', 'Çınar Fidanı', cats[0], 85, 15),
    Product('3', 'Selvi', cats[0], 3, 10),
    Product('4', 'Defne', cats[1], 140, 25),
    Product('5', 'Şimşir', cats[1], 6, 20),
    Product('6', 'Lavanta', cats[1], 90, 20),
    Product('7', 'Granit Küp Taş', cats[2], 70, 30),
    Product('8', 'Traverten Plaka', cats[2], 45, 20),
    Product('9', 'Damla Sulama Hortumu', cats[3], 60, 15),
    Product('10', 'Pop-up Sprinkler', cats[3], 4, 10),
  ];
  late final _jobs = <MaintenanceJob>[
    MaintenanceJob(id: '1', site: 'Yıldız Sitesi', task: 'Çim biçme ve budama', assignee: 'Ali', assigneeId: '2', when: _at(0, 9), status: JobStatus.inProgress),
    MaintenanceJob(id: '2', site: 'Villa Park', task: 'Sulama sistemi kontrolü', assignee: 'Zeynep', assigneeId: '3', when: _at(0, 13)),
    MaintenanceJob(id: '3', site: 'Güneş Apartmanı', task: 'Mevsimlik çiçek değişimi', assignee: 'Ali', assigneeId: '2', when: _at(1, 10)),
    MaintenanceJob(id: '4', site: 'Ofis Bahçesi', task: 'İlaçlama', assignee: 'Zeynep', assigneeId: '3', when: _at(-1, 15), status: JobStatus.done),
  ];
  int _id = 100;
  UserSettings _settings = const UserSettings(darkThemeEnabled: false, textScale: 1.0, criticalStockBadgeEnabled: true);
  int _defaultMinStock = 10;

  static DateTime _at(int dayOffset, int hour) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + dayOffset, hour);
  }

  Future<void> _wait() => delay == Duration.zero ? Future.value() : Future.delayed(delay);

  @override
  Future<User> login(String username, String password) async {
    await _wait();
    final ok = _pass[username] == password;
    final m = _users.where((x) => x.u == username);
    if (!ok || m.isEmpty) throw ApiException('E-posta veya şifre hatalı.');
    return m.first;
  }

  @override
  Future<void> logout() async {}

  @override
  Future<List<String>> categories() async {
    await _wait();
    return List.of(_categories);
  }

  @override
  Future<String> createCategory(String name) async {
    await _wait();
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ApiException('Kategori adı boş olamaz.');
    if (_categories.any((x) => x.toLowerCase() == trimmed.toLowerCase())) {
      throw ApiException('Bu kategori zaten mevcut.');
    }
    _categories.add(trimmed);
    return trimmed;
  }

  @override
  Future<List<Product>> products() async {
    await _wait();
    return List.of(_products);
  }

  @override
  Future<Product> createProduct(Product p) async {
    await _wait();
    final n = Product('${_id++}', p.name, p.cat, p.qty, p.min, categoryId: p.categoryId);
    _products.add(n);
    return n;
  }

  @override
  Future<void> updateProduct(Product p) async {
    await _wait();
    final idx = _products.indexWhere((x) => x.id == p.id);
    if (idx >= 0) _products[idx] = p;
  }

  @override
  Future<void> deleteProduct(String id) async {
    await _wait();
    _products.removeWhere((x) => x.id == id);
  }

  @override
  Future<void> setQuantity(String id, int qty, {int? delta}) async {
    await _wait();
    final idx = _products.indexWhere((x) => x.id == id);
    if (idx >= 0) _products[idx].qty = qty;
  }

  @override
  Future<List<User>> users() async {
    await _wait();
    return List.of(_users);
  }

  @override
  Future<User> createUser(String name, String username, String password, Role role) async {
    await _wait();
    final u = User(id: '${_id++}', u: username, name: name, role: role);
    _users.add(u);
    _pass[username] = password;
    return u;
  }

  @override
  Future<void> setPassword(String id, String password) async {
    await _wait();
    final u = _users.firstWhere((x) => x.id == id);
    _pass[u.u] = password;
  }

  @override
  Future<void> deleteUser(String id) async {
    await _wait();
    _users.removeWhere((x) => x.id == id);
  }

  @override
  Future<List<MaintenanceJob>> jobs() async {
    await _wait();
    return List.of(_jobs);
  }

  @override
  Future<MaintenanceJob> createJob(MaintenanceJob j) async {
    await _wait();
    final n = MaintenanceJob(
      id: '${_id++}',
      site: j.site,
      task: j.task,
      assignee: j.assignee,
      assigneeId: j.assigneeId,
      when: j.when,
      status: j.status,
    );
    _jobs.add(n);
    return n;
  }

  @override
  Future<void> setJobStatus(String id, JobStatus s) async {
    await _wait();
    final idx = _jobs.indexWhere((x) => x.id == id);
    if (idx >= 0) _jobs[idx].status = s;
  }

  @override
  Future<void> deleteJob(String id) async {
    await _wait();
    _jobs.removeWhere((x) => x.id == id);
  }

  @override
  Future<UserSettings?> fetchUserSettings() async {
    await _wait();
    return _settings;
  }

  @override
  Future<void> updateUserSettings({
    bool? darkThemeEnabled,
    String? fontSize,
    bool? criticalStockBadgeEnabled,
  }) async {
    await _wait();
    _settings = UserSettings(
      darkThemeEnabled: darkThemeEnabled ?? _settings.darkThemeEnabled,
      textScale: fontSize != null ? UserSettings.scaleFromApi(fontSize) : _settings.textScale,
      criticalStockBadgeEnabled: criticalStockBadgeEnabled ?? _settings.criticalStockBadgeEnabled,
    );
  }

  @override
  Future<int?> fetchDefaultMinStock() async {
    await _wait();
    return _defaultMinStock;
  }

  @override
  Future<void> updateDefaultMinStock(int level) async {
    await _wait();
    _defaultMinStock = level;
  }
}

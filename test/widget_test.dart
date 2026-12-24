import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:makpeyzaj/data/api_repository.dart';
import 'package:flutter/material.dart';
import 'package:makpeyzaj/anasayfa.dart';
import 'package:makpeyzaj/bildirimler.dart';
import 'package:makpeyzaj/models.dart';
import 'package:makpeyzaj/state.dart';

void main() {
  testWidgets('çalışan ana sayfası veriler sonradan gelince güncellenir', (t) async {
    st.user = User(id: '2', u: 'ali@test.com', name: 'Ali', role: Role.worker);
    addTearDown(() => st..user = null..items = []);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: HomePage())));
    expect(find.text('14'), findsNothing);
    st.items = [Product('1', 'Selvi', 'Ağaçlar', 14, 2)];
    st.clearError(); // dinleyicilere haber verir
    await t.pump();
    expect(find.text('14'), findsWidgets); // özet kartı ve grafik

    // Kategori kartı, toplam ürün ile kritik stok arasında durur
    double x(String m) => t.getCenter(find.text(m)).dx;
    expect(x('Toplam Ürün') < x('Kategori') && x('Kategori') < x('Kritik Stok'), isTrue);
  });

  testWidgets('gün sonu raporu tüm satırlarıyla görünür ve stoklara götürür', (t) async {
    final rapor = TaskNotification.fromJson({
      'id': 9, 'title': 'Gün sonu stok raporu - 24.12.2026', 'type': 'GENERAL',
      'message': 'Toplam: 5 eklendi, 4 çıkarıldı\n\nAli: 5 eklendi, 4 çıkarıldı\n• Selvi: 5 eklendi, 4 çıkarıldı',
    });
    addTearDown(() => st.user = null);
    st.user = User(id: '1', u: 'a@test.com', name: 'Mert', role: Role.admin);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Alerts([rapor]))));
    expect(find.textContaining('• Selvi: 5 eklendi, 4 çıkarıldı'), findsOneWidget);
    expect(rapor.isReport, isTrue);
    await t.tap(find.text(rapor.title));
    expect(st.tab, 'stock');
  });

  test('panel okunmuş olsa da son 5 bildirimi ve tüm okunmamışları gösterir', () {
    TaskNotification n(int gun, bool okundu) => TaskNotification(
        id: '$gun', title: '', message: '', isRead: okundu, createdAt: DateTime(2026, 12, gun));
    final s = AppState(ApiRepository('http://localhost'));
    s.taskNotifications = [for (var g = 1; g <= 8; g++) n(g, g != 2)];
    s.notifications = [
      StockNotification(id: '9', title: '', message: '', isRead: true,
          createdAt: DateTime(2026, 12, 9), categoryName: null, resolved: false),
    ];
    expect(s.panelNotifications.map((x) => x.id), ['9', '8', '7', '6', '5', '2']);
    expect(s.badgeCount, 1);
  });

  test('özel bakım periyodu backend alanlarıyla gidip gelir', () {
    final j = MaintenanceJob.fromJson({
      'id': 1, 'name': 'Site', 'scheduledDateTime': '2026-12-28T10:00:00',
      'period': 'CUSTOM', 'periodInterval': 10, 'periodUnit': 'DAY',
    });
    expect(j.periodLabel, '10 günde bir');
    expect(j.toJson(), containsPair('periodInterval', 10));
    expect(j.toJson(), containsPair('periodUnit', 'DAY'));
  });

  group('ApiRepository backend sözleşme testleri', () {
    test('login, categories, stocks, users, projects ve settings uç noktaları backend DTO formatıyla uyumlu çalışır', () async {
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      final client = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''}');
        final path = req.url.path;
        if (req.method == 'POST' && path == '/api/auth/login') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['email'], 'admin@makpeyzaj.com');
          expect(body['password'], 'admin123');
          return http.Response(
            jsonEncode({
              'token': 'jwt-123',
              'user': {'id': 1, 'fullName': 'Mert', 'email': 'admin@makpeyzaj.com', 'role': 'ADMIN'},
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        expect(req.headers['Authorization'], 'Bearer jwt-123');

        if (req.method == 'GET' && path == '/api/categories') {
          return http.Response(
            jsonEncode([
              {'id': 10, 'name': 'Ağaçlar', 'isActive': true, 'stockCount': 1},
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'POST' && path == '/api/categories') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['name'], 'Süs Bitkileri');
          return http.Response(
            jsonEncode({'id': 11, 'name': 'Süs Bitkileri', 'isActive': true, 'stockCount': 0}),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'GET' && path == '/api/stocks') {
          return http.Response(
            jsonEncode([
              {
                'id': 5,
                'name': 'Selvi',
                'categoryId': 10,
                'categoryName': 'Ağaçlar',
                'quantity': 3,
                'minStockLevel': 10,
                'status': 'KRITIK',
                'isActive': true,
              }
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'PATCH' && path == '/api/stocks/5/quantity') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['amount'], 2);
          return http.Response(
            jsonEncode({'id': 5, 'quantity': 5}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'POST' && path == '/api/users') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['fullName'], 'Veli');
          expect(body['email'], 'veli@makpeyzaj.com');
          expect(body['role'], 'STAFF');
          return http.Response(
            jsonEncode({'id': 2, 'fullName': 'Veli', 'email': 'veli@makpeyzaj.com', 'role': 'STAFF'}),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'PUT' && path == '/api/users/2/password') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['password'], 'YeniSifre1');
          return http.Response('', 204);
        }
        if (req.method == 'POST' && path == '/api/projects') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['name'], 'Yıldız Sitesi');
          expect(body['description'], 'Budama');
          expect(body['assignedUserId'], 2);
          expect(body['status'], 'PLANNED');
          return http.Response(
            jsonEncode({
              'id': 9,
              'name': 'Yıldız Sitesi',
              'description': 'Budama',
              'scheduledDateTime': '2026-12-15T10:00:00',
              'status': 'PLANNED',
              'assignedUserId': 2,
              'assignedUserFullName': 'Veli',
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'PATCH' && path == '/api/projects/9/status') {
          expect(req.url.queryParameters['status'], 'COMPLETED');
          return http.Response(jsonEncode({'id': 9, 'status': 'COMPLETED'}), 200);
        }
        if (req.method == 'GET' && path == '/api/settings/me') {
          return http.Response(
            jsonEncode({'darkThemeEnabled': true, 'fontSize': 'LARGE', 'criticalStockBadgeEnabled': false}),
            200,
          );
        }
        if (req.method == 'GET' && path == '/api/settings/stock-defaults') {
          return http.Response(jsonEncode({'defaultMinStockLevel': 15}), 200);
        }
        if (req.method == 'GET' && path == '/api/stocks/5/movements') {
          return http.Response(
            jsonEncode([
              {'id': 1, 'stockId': 5, 'movementType': 'IN', 'quantity': 3, 'movementDate': '2026-12-01T09:00:00'},
            ]),
            200,
          );
        }
        if (req.method == 'POST' && path == '/api/v1/stock-logs/damage') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['productTypeId'], 5);
          expect(body['quantity'], 1);
          return http.Response(jsonEncode({'id': 2, 'movementType': 'OUT', 'quantity': 1}), 200);
        }
        if (req.method == 'GET' && path == '/api/stock-notifications') {
          return http.Response(
            jsonEncode([
              {'id': 7, 'title': 'Kritik stok', 'message': 'Selvi kritik seviyede', 'isRead': false, 'createdAt': '2026-12-15T08:00:00', 'resolved': false},
            ]),
            200,
          );
        }
        if (req.method == 'GET' && path == '/api/stock-notifications/unread-count') {
          return http.Response(jsonEncode({'unreadCount': 1}), 200);
        }
        if (req.method == 'GET' && path == '/api/notifications') {
          return http.Response(
            jsonEncode([
              {'id': 8, 'title': 'Yeni bakim', 'message': 'Budama', 'type': 'MAINTENANCE_TIME', 'insertDateTime': '2026-12-15T08:00:00'},
            ]),
            200,
          );
        }
        if (req.method == 'PATCH' && path == '/api/notifications/read') {
          expect(req.url.queryParameters['ids'], '8,7');
          return http.Response('', 204);
        }
        if (req.method == 'GET' && path == '/api/v1/dashboard/summary') {
          return http.Response(jsonEncode({'activeProductCount': 4, 'criticalStockCount': 1}), 200);
        }
        if (req.method == 'PATCH' && path == '/api/projects/9/stop-period') {
          return http.Response(jsonEncode({'id': 9, 'period': 'NONE'}), 200);
        }
        if (req.method == 'GET' && path == '/api/settings/account') {
          return http.Response(
            jsonEncode({'id': 1, 'fullName': 'Mert', 'email': 'admin@makpeyzaj.com', 'role': 'ADMIN'}),
            200,
          );
        }
        return http.Response('Not found: ${req.method} $path', 404);
      });

      final repo = ApiRepository('http://localhost:8080/api', client: client);
      final user = await repo.login('admin@makpeyzaj.com', 'admin123');
      expect(user.role, Role.admin);
      expect(user.name, 'Mert');

      final catList = await repo.categories();
      expect(catList, ['Ağaçlar']);
      expect(await repo.createCategory('Süs Bitkileri'), 'Süs Bitkileri');

      final prods = await repo.products();
      expect(prods.single.name, 'Selvi');
      expect(prods.single.cat, 'Ağaçlar');
      expect(prods.single.qty, 3);
      expect(prods.single.min, 10);

      expect(await repo.changeQuantity('5', 2), 5);

      final createdUser = await repo.createUser('Veli', 'veli@makpeyzaj.com', '1234', Role.worker);
      expect(createdUser.role, Role.worker);
      await repo.setPassword('2', 'YeniSifre1');

      final createdJob = await repo.createJob(MaintenanceJob(
        id: '',
        site: 'Yıldız Sitesi',
        task: 'Budama',
        assignee: 'Veli',
        assigneeId: '2',
        when: DateTime(2026, 12, 15, 10, 0),
      ));
      expect(createdJob.id, '9');
      expect(createdJob.assignee, 'Veli');
      await repo.setJobStatus('9', JobStatus.done);

      final settings = await repo.fetchUserSettings();
      expect(settings?.darkThemeEnabled, isTrue);
      expect(settings?.textScale, 1.15);
      expect(settings?.criticalStockBadgeEnabled, isFalse);

      expect(await repo.fetchDefaultMinStock(), 15);
      expect(calls, contains('PATCH /api/projects/9/status?status=COMPLETED'));

      final hareketler = await repo.movements('5');
      expect(hareketler.single.type, 'IN');
      expect(hareketler.single.typeLabel, 'Giriş');

      await repo.reportDamage('5', 1, 'kırıldı');

      final bildirimler = await repo.notifications();
      expect(bildirimler.single.title, 'Kritik stok');
      expect(await repo.unreadNotificationCount(), 1);
      final gorevBildirimleri = await repo.taskNotifications();
      expect(gorevBildirimleri.single.createdAt, DateTime(2026, 12, 15, 8));
      await repo.markNotificationsRead(['8', '7']);

      final ozet = await repo.dashboardSummary();
      expect(ozet.activeProductCount, 4);
      expect(ozet.criticalStockCount, 1);

      await repo.stopJobPeriod('9');

      // "Beni hatırla" ile giriş yapılırsa token kalıcı depoda saklanır ve yeni bir
      // ApiRepository örneği (uygulamanın yeniden açılması gibi) onu geri yükleyebilir.
      await repo.login('admin@makpeyzaj.com', 'admin123', rememberMe: true);
      final repo2 = ApiRepository('http://localhost:8080/api', client: client);
      final restored = await repo2.restoreSession();
      expect(restored?.name, 'Mert');
      expect(restored?.role, Role.admin);

      // Çıkış yapınca kalıcı token da silinir; bir daha oturum geri yüklenemez.
      await repo.logout();
      final repo3 = ApiRepository('http://localhost:8080/api', client: client);
      expect(await repo3.restoreSession(), isNull);
    });
  });
}

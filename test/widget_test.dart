import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:makpeyzaj/data/api_repository.dart';
import 'package:makpeyzaj/data/mock_repository.dart';
import 'package:makpeyzaj/main.dart';
import 'package:makpeyzaj/models.dart';
import 'package:makpeyzaj/state.dart';

void main() {
  setUp(() {
    st = AppState(MockRepository(delay: Duration.zero));
  });

  testWidgets('Giriş ekranı açılır ve admin girişiyle kategori eklenebilir', (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    expect(find.text('MAK PEYZAJ'), findsOneWidget);
    expect(find.text('Giriş yap'), findsOneWidget);

    final err = await st.login('admin@makpeyzaj.com', 'admin123');
    expect(err, isNull);
    await tester.pumpAndSettle();

    expect(find.text('Ana Sayfa'), findsWidgets);

    final ok = await st.addCategory('Çiçekler');
    expect(ok, isTrue);
    expect(st.categories, contains('Çiçekler'));

    st.go('stock');
    await tester.pumpAndSettle();
    expect(find.text('Çiçekler'), findsOneWidget);
    expect(find.text('Kategori ekle'), findsOneWidget);
  });

  group('ApiRepository backend sözleşme testleri', () {
    test('login, categories, stocks, users, projects ve settings uç noktaları backend DTO formatıyla uyumlu çalışır', () async {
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

      await repo.setQuantity('5', 5, delta: 2);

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
    });
  });
}

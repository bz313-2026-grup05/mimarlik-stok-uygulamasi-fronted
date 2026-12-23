import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:makpeyzaj/arkaplan.dart';
import 'package:makpeyzaj/data/api_repository.dart';
import 'package:makpeyzaj/data/repository.dart';
import 'package:makpeyzaj/giris.dart';
import 'package:makpeyzaj/models.dart';
import 'package:makpeyzaj/state.dart';

/// Yol -> yanıt eşlemeli sahte sunucu. Tanımsız GET istekleri boş liste döner.
class Sunucu {
  final yanit = <String, (int, Object?) Function(http.Request)>{};
  final istekler = <http.Request>[];

  ApiRepository repo() => ApiRepository('http://s/api', client: MockClient((r) async {
        istekler.add(r);
        final f = yanit['${r.method} ${r.url.path.substring(4)}'];
        final (kod, govde) = f?.call(r) ?? (r.method == 'GET' ? (200, []) : (404, null));
        return http.Response(govde == null ? '' : jsonEncode(govde), kod,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }));

  Map<String, dynamic> govde(String metot, String yol) => jsonDecode(istekler
      .lastWhere((r) => r.method == metot && r.url.path == '/api$yol')
      .body) as Map<String, dynamic>;

  int sayi(String metot, String yol) =>
      istekler.where((r) => r.method == metot && r.url.path == '/api$yol').length;
}

class SahteArkaPlan implements ArkaPlan {
  final cagri = <String>[];
  @override
  Future<void> basla() async => cagri.add('basla');
  @override
  Future<void> durdur() async => cagri.add('durdur');
  @override
  Future<void> duyurulduSay(Iterable<String> ids) async {}
}

User kisi(String id, String ad, {Role rol = Role.worker, bool aktif = true}) =>
    User(id: id, u: 'k$id@x.com', name: ad, role: rol, isActive: aktif);

Map<String, dynamic> stok(int adet) => {
      'id': 5, 'name': 'Selvi', 'categoryName': 'Ağaçlar', 'quantity': adet, 'minStockLevel': 10,
    };

MaintenanceJob is_(String id, {String gorevli = '2', DateTime? when, JobStatus durum = JobStatus.planned}) =>
    MaintenanceJob(
        id: id, site: 'Site', task: 'Budama', assignee: 'Ali', assigneeId: gorevli,
        address: 'Adres 1', status: durum,
        when: when ?? DateTime.now().add(const Duration(days: 2)));

void main() {
  late Sunucu s;
  late AppState st;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    s = Sunucu();
    st = AppState(s.repo())..user = kisi('1', 'Mert', rol: Role.admin);
  });

  group('stok adedi', () {
    setUp(() => st.items = [Product('5', 'Selvi', 'Ağaçlar', 20, 10)]);

    test('yeni adet, görülen adetle birlikte gönderilir; azaltma yalnızca farkı gönderir', () async {
      s.yanit['PATCH /stocks/5/quantity'] = (r) => (200, stok(17));
      expect(await st.setQty(st.items.first, 25), isNull);
      expect(s.govde('PATCH', '/stocks/5/quantity'), {'amount': 5, 'expectedQuantity': 20});
      expect(st.items.first.qty, 17, reason: 'sunucunun döndüğü adet kullanılmalı');

      expect(await st.decreaseQty(st.items.first, 3), isNull);
      expect(s.govde('PATCH', '/stocks/5/quantity'), {'amount': -3});
    });

    test('409 gelirse liste yenilenir ve mesaj gösterilir', () async {
      s.yanit['PATCH /stocks/5/quantity'] = (r) => (409, {'message': 'Stok değişmiş.'});
      s.yanit['GET /stocks'] = (r) => (200, [stok(5)]);
      expect(await st.setQty(st.items.first, 25), 'Stok değişmiş.');
      expect(st.items.single.qty, 5);
    });

    test('ürün düzenlemede adet yalnızca değiştirildiyse gönderilir', () async {
      s.yanit['GET /categories'] = (r) => (200, [{'id': 1, 'name': 'Ağaçlar'}]);
      s.yanit['PUT /stocks/5'] = (r) => (200, stok(20));
      expect(await st.edit(Product('5', 'Selvi 2', 'Ağaçlar', 20, 10), seenQty: 20), isNull);
      expect(s.govde('PUT', '/stocks/5').keys, isNot(contains('quantity')));

      expect(await st.edit(Product('5', 'Selvi', 'Ağaçlar', 30, 10), seenQty: 20), isNull);
      expect(s.govde('PUT', '/stocks/5'), allOf(containsPair('quantity', 30), containsPair('expectedQuantity', 20)));
    });
  });

  group('hatırlanan oturum', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({'remembered_token': 't'});
      st.user = null;
    });
    Future<String?> token() async => (await SharedPreferences.getInstance()).getString('remembered_token');

    test('sunucu hatasında silinmez, tekrar denenince oturum açılır', () async {
      s.yanit['GET /settings/account'] = (r) => (503, null);
      await st.tryRestoreSession();
      expect(st.user, isNull);
      expect(st.restoreError, isNotNull);
      expect(await token(), 't');

      s.yanit['GET /settings/account'] = (r) => (200, {'id': 1, 'fullName': 'Mert', 'email': 'm@x.com', 'role': 'ADMIN'});
      await st.tryRestoreSession();
      expect(st.user?.name, 'Mert');
      expect(st.restoreError, isNull);
      await st.logout(); // bildirim zamanlayıcısını da durdurur
    });

    test('401 gelirse silinir', () async {
      s.yanit['GET /settings/account'] = (r) => (401, {'message': 'Oturum geçersiz.'});
      await st.tryRestoreSession();
      expect(st.restoreError, isNull);
      expect(await token(), isNull);
    });
  });

  test('arka plan denetimi yalnızca "Beni hatırla" ile başlar, çıkışta durur', () async {
    final a = SahteArkaPlan();
    st = AppState(s.repo(), arkaPlan: a);
    s.yanit['POST /auth/login'] = (r) => (200, {'token': 't', 'user': {'id': 1, 'fullName': 'M', 'email': 'm@x.com', 'role': 'ADMIN'}});
    await st.login('m@x.com', 'x');
    expect(a.cagri, isNot(contains('basla')));
    await st.logout();
    a.cagri.clear();
    await st.login('m@x.com', 'x', rememberMe: true);
    expect(a.cagri, ['basla']);
    await st.logout();
    expect(a.cagri.last, 'durdur');
  });

  test('arka planda aynı bildirim iki kez duyurulmaz, okunmuşlar duyurulmaz', () async {
    s.yanit['GET /notifications'] = (r) => (200, [
          {'id': 8, 'title': 'Yeni', 'isRead': false},
          {'id': 7, 'title': 'Eski', 'isRead': true},
        ]);
    s.yanit['GET /settings/me'] = (r) => (200, {'criticalStockBadgeEnabled': false});
    expect(await yeniBildirimler(s.repo()), isEmpty, reason: 'kayıtlı oturum yok');
    SharedPreferences.setMockInitialValues({'remembered_token': 't'});
    expect((await yeniBildirimler(s.repo())).map((n) => n.id), ['8']);
    expect(await yeniBildirimler(s.repo()), isEmpty);
    expect(s.istekler.last.url.query, 'limit=5');
    expect(s.sayi('GET', '/stock-notifications'), 0, reason: 'stok bildirimi ayarı kapalı');
  });

  group('bakım', () {
    test('aynı adlı çalışanlarda iş seçilen kişiye atanır, pasif çalışana atanamaz', () async {
      st.users = [kisi('2', 'Ali'), kisi('3', 'Ali'), kisi('4', 'Can', aktif: false)];
      s.yanit['POST /projects'] = (r) => (201, {'id': 9, ...jsonDecode(r.body) as Map});
      expect(await st.addJob(is_('', gorevli: '3')), isNull);
      expect(s.govde('POST', '/projects')['assignedUserId'], 3);
      expect(st.userLabel(st.users[0]), 'Ali (k2@x.com)');
      expect(st.userLabel(st.users[2]), 'Can');
      expect(await st.addJob(is_('', gorevli: '4')), 'Görevli seç.');
    });

    test('düzenlemede gizli alanlar korunur, geciken iş tarihi değişmeden kaydedilir', () async {
      st.users = [kisi('2', 'Ali')];
      final dun = DateTime.now().subtract(const Duration(days: 1));
      final eski = is_('9', when: dun);
      st.jobs = [eski];
      expect(eski.overdue, isTrue);
      expect(is_('1', when: dun, durum: JobStatus.done).overdue, isFalse);
      s.yanit['PUT /projects/9'] = (r) => (200, {'id': 9, ...jsonDecode(r.body) as Map});
      expect(await st.updateJob(eski, is_('9', when: dun)..site = 'Yeni'), isNull);
      expect(s.govde('PUT', '/projects/9')['address'], 'Adres 1');
      expect(st.jobs.single.site, 'Yeni');
      expect(await st.updateJob(is_('9', durum: JobStatus.done), is_('9')), isNotNull);
    });

    test('çalışan yalnızca kendi açık işini değiştirir; tamamlanınca liste yenilenir', () async {
      st.user = kisi('2', 'Ali');
      final baskasi = is_('1', gorevli: '3'), kendi = is_('9');
      st.jobs = [baskasi, kendi];
      s.yanit['PATCH /projects/9/status'] = (r) => (200, null);
      s.yanit['GET /projects'] = (r) => (200, [
            for (final id in [9, 10]) {'id': id, 'assignedUserId': 2, 'scheduledDateTime': '2026-12-31T10:00:00'},
          ]);
      await st.setJobStatus(baskasi, JobStatus.done);
      expect(s.istekler, isEmpty);
      await st.setJobStatus(kendi, JobStatus.done);
      expect(st.jobs.map((j) => j.id), ['9', '10']);
      expect(st.canChangeStatus(is_('9', durum: JobStatus.done)), isFalse);
    });
  });

  test('zayıf şifre sunucuya gönderilmeden reddedilir', () async {
    expect(await st.addUser('Ali', 'a@x.com', '1234', Role.worker), isNotNull);
    expect(await st.setPassword(kisi('2', 'Ali'), 'rakamsizsifre'), isNotNull);
    expect(s.istekler, isEmpty);
  });

  test('çalışan pasife alınır; kendi e-postasını değiştiren yönetici çıkış yapar', () async {
    st.users = [st.user!, kisi('2', 'Ali')];
    s.yanit['PATCH /users/2/active'] = (r) => (200, {'id': 2, 'fullName': 'Ali', 'email': 'k2@x.com', 'role': 'STAFF', 'isActive': false});
    expect(await st.setUserActive(st.users[1], false), isNull);
    expect(st.activeUsers.map((u) => u.id), ['1']);

    s.yanit['PUT /users/1'] = (r) => (200, {'id': 1, 'fullName': 'Mert', 'email': 'yeni@x.com', 'role': 'ADMIN'});
    expect(await st.updateUser(st.users[0], 'Mert', 'yeni@x.com', Role.admin), isNull);
    expect(st.user, isNull);
    expect(st.error, contains('E-posta'));
  });

  test('kategori yeniden adlandırılırken açıklaması korunur', () async {
    s.yanit['GET /categories'] = (r) => (200, [{'id': 1, 'name': 'Ağaçlar', 'description': 'not'}]);
    s.yanit['PUT /categories/1'] = (r) => (200, {'id': 1});
    final repo = s.repo();
    await repo.renameCategory('Ağaçlar', 'Ağaç');
    expect(s.govde('PUT', '/categories/1'), {'name': 'Ağaç', 'description': 'not'});
  });

  test('alan bazlı doğrulama hataları genel mesajın yerine gösterilir', () async {
    s.yanit['POST /categories'] = (r) => (400, {'message': 'İstek doğrulaması başarısız.', 'validationErrors': {'name': 'Ad çok uzun.'}});
    await expectLater(s.repo().createCategory('x'),
        throwsA(isA<ApiException>().having((e) => e.message, 'mesaj', 'Ad çok uzun.')));
  });

  test('yedek ham dosya olarak iner, hata sunucu mesajıyla gelir', () async {
    var kod = 200;
    final repo = ApiRepository('http://s/api', client: MockClient((r) async {
      expect(r.url.path, '/api/backup');
      return kod == 200
          ? http.Response.bytes(utf8.encode('-- yedek ğ'), 200)
          : http.Response.bytes(utf8.encode('{"message":"Yetki yok"}'), kod);
    }));
    expect(utf8.decode(await repo.backup()), '-- yedek ğ');
    kod = 403;
    await expectLater(repo.backup(),
        throwsA(isA<ApiException>().having((e) => e.message, 'mesaj', 'Yetki yok')));
  });

  testWidgets('uyuyan sunucu beklenir, uyandıktan sonra süre kısalır', (t) async {
    var gecikme = const Duration(seconds: 160);
    final repo = ApiRepository('http://s/api', client: MockClient((r) async {
      await Future<void>.delayed(gecikme);
      return http.Response('[]', 200);
    }));
    List<Object>? ilk;
    repo.categories().then((l) => ilk = l);
    await t.pump(const Duration(seconds: 100));
    expect(ilk, isNull);
    await t.pump(const Duration(seconds: 61));
    expect(ilk, isEmpty);

    Object? hata;
    gecikme = const Duration(seconds: 30);
    repo.categories().then((_) {}, onError: (Object e) {
      hata = e;
    });
    await t.pump(const Duration(seconds: 16));
    expect(hata, isA<ApiException>());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('uzun beklemede uyanma notu görünür', (t) async {
    await t.pumpWidget(const MaterialApp(home: UyanmaNotu()));
    expect(find.textContaining('Sunucu uyanıyor'), findsNothing);
    await t.pump(const Duration(seconds: 6));
    expect(find.textContaining('Sunucu uyanıyor'), findsOneWidget);
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'config.dart';
import 'data/api_repository.dart';
import 'models.dart';

/// Uygulama kapalıyken gelen bildirimler. AppState bu arayüzü kullanır; testlerde verilmez.
abstract interface class ArkaPlan {
  /// "Beni hatırla" ile oturum açıldığında düzenli denetimi başlatır.
  Future<void> basla();

  /// Oturum kapanınca denetimi ve ekrandaki bildirimleri kaldırır.
  Future<void> durdur();

  /// Uygulama içinde görülen bildirimler telefonda ayrıca duyurulmaz.
  Future<void> duyurulduSay(Iterable<String> ids);
}

const _gorev = 'bildirim-denetimi';
const _duyurulanKey = 'announced_notification_ids';
final _bildirim = FlutterLocalNotificationsPlugin();

/// Daha önce duyurulmamış okunmamış bildirimleri döner ve duyuruldu olarak kaydeder.
/// Hatırlanan oturum yoksa boş döner.
Future<List<AppNotification>> yeniBildirimler(ApiRepository repo) async {
  if (!await repo.loadRememberedToken()) return const [];
  final stokIstenir =
      (await repo.fetchUserSettings())?.criticalStockBadgeEnabled ?? true;
  final gelen = <AppNotification>[
    ...await repo.taskNotifications(),
    if (stokIstenir) ...await repo.notifications(),
  ];
  final prefs = await SharedPreferences.getInstance();
  final eski = (prefs.getStringList(_duyurulanKey) ?? const []).toSet();
  final yeni = [
    for (final n in gelen)
      if (!n.isRead && !eski.contains(n.id)) n,
  ];
  await duyurulanlariKaydet(yeni.map((n) => n.id));
  return yeni;
}

Future<void> duyurulanlariKaydet(Iterable<String> ids) async {
  final prefs = await SharedPreferences.getInstance();
  final l = prefs.getStringList(_duyurulanKey) ?? const [];
  final yeni = ids.where((i) => !l.contains(i)).toList();
  if (yeni.isEmpty) return;
  final hepsi = [...l, ...yeni];
  // Liste sınırsız büyümesin; eski bildirimler zaten okunmuş olur.
  await prefs.setStringList(_duyurulanKey,
      hepsi.length > 500 ? hepsi.sublist(hepsi.length - 500) : hepsi);
}

Future<void> _bildirimleriHazirla() => _bildirim.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_bildirim'),
      ),
    );

/// WorkManager'ın ayrı bir isolate'te çalıştırdığı giriş noktası.
@pragma('vm:entry-point')
void arkaPlanGirisi() {
  Workmanager().executeTask((_, __) async {
    try {
      final yeni = await yeniBildirimler(ApiRepository(baseUrl));
      if (yeni.isEmpty) return true;
      await _bildirimleriHazirla();
      for (final n in yeni) {
        await _bildirim.show(
          id: int.tryParse(n.id) ?? n.id.hashCode & 0x7fffffff,
          title: n.title,
          body: n.message,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'gorev_ve_stok',
              'Görev ve stok bildirimleri',
              importance: Importance.high,
              priority: Priority.high,
              styleInformation: BigTextStyleInformation(n.message), // genişletince tamamı okunur
            ),
          ),
        );
      }
    } catch (_) {
      // İnternet yoksa bir sonraki denetimde yeniden denenir.
    }
    return true;
  });
}

/// Yalnızca Android'de çalışır; diğer platformlarda hiçbir şey yapmaz.
class AndroidArkaPlan implements ArkaPlan {
  bool get _destekli =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Bildirim altyapısındaki bir hata uygulamanın kendisini etkilememeli.
  Future<void> _dene(Future<void> Function() is_) async {
    if (!_destekli) return;
    try {
      await is_();
    } catch (e) {
      debugPrint('Arka plan bildirimleri: $e');
    }
  }

  @override
  Future<void> basla() => _dene(() async {
        await _bildirimleriHazirla();
        await _bildirim
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
        await Workmanager().initialize(arkaPlanGirisi);
        await Workmanager().registerPeriodicTask(
          _gorev,
          _gorev,
          frequency: const Duration(minutes: 15), // Android'in izin verdiği en kısa aralık
          constraints: Constraints(networkType: NetworkType.connected),
        );
      });

  @override
  Future<void> durdur() => _dene(() async {
        await Workmanager().initialize(arkaPlanGirisi);
        await Workmanager().cancelByUniqueName(_gorev);
        await _bildirim.cancelAll();
        await (await SharedPreferences.getInstance()).remove(_duyurulanKey);
      });

  @override
  Future<void> duyurulduSay(Iterable<String> ids) =>
      _dene(() => duyurulanlariKaydet(ids));
}

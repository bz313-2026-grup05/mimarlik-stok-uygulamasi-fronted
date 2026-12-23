import 'package:flutter/material.dart';

enum Role {
  admin,
  worker;

  /// Backend enum adı (`ADMIN` / `STAFF`).
  String get api => this == Role.admin ? 'ADMIN' : 'STAFF';
  static Role fromApi(String s) =>
      s.toUpperCase() == 'ADMIN' ? Role.admin : Role.worker;
}

class User {
  final String id, u, name;
  final Role role;
  User({
    required this.id,
    required this.u,
    required this.name,
    required this.role,
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: '${j['id']}',
        u: '${j['email'] ?? j['username']}', // e-posta adresi
        name: '${j['fullName'] ?? j['name']}',
        role: Role.fromApi('${j['role']}'),
      );
}

class Product {
  String id, name, cat;
  int qty, min;
  Product(this.id, this.name, this.cat, this.qty, this.min);

  bool get low => qty <= min;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        '${j['id']}',
        '${j['name']}',
        '${j['categoryName']}',
        (j['quantity'] as num).toInt(),
        (j['minStockLevel'] as num? ?? 0).toInt(),
      );
}

enum JobStatus { planned, waiting, inProgress, done }

/// Bakımın tekrarlama sıklığı. `none` tek seferliktir; diğerleri tamamlandığında
/// backend otomatik olarak bir sonraki tekrarı oluşturur.
enum JobPeriod { none, weekly, biweekly, monthly, quarterly, yearly }

extension JobPeriodX on JobPeriod {
  String get label => switch (this) {
        JobPeriod.none => 'Tek seferlik',
        JobPeriod.weekly => 'Haftalık',
        JobPeriod.biweekly => '2 haftada bir',
        JobPeriod.monthly => 'Aylık',
        JobPeriod.quarterly => '3 aylık',
        JobPeriod.yearly => 'Yıllık',
      };

  String get api => switch (this) {
        JobPeriod.none => 'NONE',
        JobPeriod.weekly => 'WEEKLY',
        JobPeriod.biweekly => 'BIWEEKLY',
        JobPeriod.monthly => 'MONTHLY',
        JobPeriod.quarterly => 'QUARTERLY',
        JobPeriod.yearly => 'YEARLY',
      };

  static JobPeriod fromApi(String? s) => switch (s) {
        'WEEKLY' => JobPeriod.weekly,
        'BIWEEKLY' => JobPeriod.biweekly,
        'MONTHLY' => JobPeriod.monthly,
        'QUARTERLY' => JobPeriod.quarterly,
        'YEARLY' => JobPeriod.yearly,
        _ => JobPeriod.none,
      };
}

class MaintenanceJob {
  // Backend'de "site/müşteri" projenin ana adı (name), "yapılacak iş" ise açıklamasıdır (description).
  String id, site, task, assignee;

  /// Görevli çalışanın backend id'si; sunucuya gönderilmeden önce state.dart tarafından
  /// `assignee` adına göre doldurulur (bakım ekleme formunda görevli ada göre seçilir).
  String assigneeId;
  DateTime when;
  JobStatus status;
  JobPeriod period;
  DateTime? periodEndDate;

  /// Bu bakımla ilişkilendirilmiş stok ürünü (opsiyonel).
  String? productId;
  String? productName;
  MaintenanceJob({
    required this.id,
    required this.site,
    required this.task,
    required this.assignee,
    required this.when,
    this.status = JobStatus.planned,
    this.assigneeId = '',
    this.period = JobPeriod.none,
    this.periodEndDate,
    this.productId,
    this.productName,
  });

  static String statusToApi(JobStatus s) => switch (s) {
        JobStatus.planned => 'PLANNED',
        JobStatus.waiting => 'WAITING',
        JobStatus.inProgress => 'IN_PROGRESS',
        JobStatus.done => 'COMPLETED',
      };

  factory MaintenanceJob.fromJson(Map<String, dynamic> j) => MaintenanceJob(
        id: '${j['id']}',
        site: '${j['name'] ?? ''}',
        task: '${j['description'] ?? ''}',
        assignee: '${j['assignedUserFullName'] ?? '-'}',
        assigneeId: '${j['assignedUserId']}',
        when: DateTime.parse('${j['scheduledDateTime']}'),
        status: switch ('${j['status']}') {
          'WAITING' => JobStatus.waiting,
          'IN_PROGRESS' => JobStatus.inProgress,
          'COMPLETED' => JobStatus.done,
          _ => JobStatus.planned,
        },
        period: JobPeriodX.fromApi(j['period'] as String?),
        periodEndDate: j['periodEndDate'] == null
            ? null
            : DateTime.parse('${j['periodEndDate']}'),
        productId: j['productId'] == null ? null : '${j['productId']}',
        productName: j['productName'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'name': site,
        'description': task.isEmpty ? null : task,
        'assignedUserId': int.tryParse(assigneeId),
        'scheduledDateTime': when.toIso8601String(),
        'status': statusToApi(status),
        'period': period.api,
        'periodEndDate': periodEndDate == null
            ? null
            : '${periodEndDate!.year.toString().padLeft(4, '0')}-${periodEndDate!.month.toString().padLeft(2, '0')}-${periodEndDate!.day.toString().padLeft(2, '0')}',
        'productId': productId == null ? null : int.tryParse(productId!),
      };
}

/// Kritik stok bildirimi (backend `StockNotificationResponseDto` karşılığı).
class StockNotification {
  final String id;
  final String title, message;
  final bool isRead;
  final DateTime createdAt;
  final String? categoryName;
  final bool resolved;
  const StockNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
    required this.categoryName,
    required this.resolved,
  });

  factory StockNotification.fromJson(Map<String, dynamic> j) =>
      StockNotification(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        message: '${j['message'] ?? ''}',
        isRead: j['isRead'] == true,
        createdAt: DateTime.parse('${j['createdAt']}'),
        categoryName: j['categoryName'] as String?,
        resolved: j['resolved'] == true,
      );
}

/// Ürüne ait stok hareketi (backend `StockMovementResponseDto` karşılığı).
class StockMovement {
  final String id;
  final String type; // IN / OUT / ADJUSTMENT / RETURN
  final num quantity;
  final DateTime date;
  final String? referenceNo;
  final String? description;
  const StockMovement({
    required this.id,
    required this.type,
    required this.quantity,
    required this.date,
    this.referenceNo,
    this.description,
  });

  String get typeLabel => switch (type) {
        'IN' => 'Giriş',
        'OUT' => 'Çıkış',
        'ADJUSTMENT' => 'Düzeltme',
        'RETURN' => 'İade',
        _ => type,
      };

  factory StockMovement.fromJson(Map<String, dynamic> j) => StockMovement(
        id: '${j['id']}',
        type: '${j['movementType']}',
        quantity: j['quantity'] as num? ?? 0,
        date: DateTime.parse('${j['movementDate']}'),
        referenceNo: j['referenceNo'] as String?,
        description: j['description'] as String?,
      );
}

/// Gösterge paneli özeti (backend `DashboardSummaryDto` karşılığı; her zaman dolu olmayan alanlar hariçtir).
class DashboardSummary {
  final int activeProductCount;
  final int criticalStockCount;
  const DashboardSummary({
    required this.activeProductCount,
    required this.criticalStockCount,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> j) => DashboardSummary(
        activeProductCount: (j['activeProductCount'] as num? ?? 0).toInt(),
        criticalStockCount: (j['criticalStockCount'] as num? ?? 0).toInt(),
      );
}

/// Ayarlar ekranındaki görünüm/bildirim tercihleri (backend `UserSettings*Dto` karşılığı).
class UserSettings {
  final bool darkThemeEnabled;
  final double textScale; // 0.9 Küçük, 1.0 Normal, 1.15 Büyük
  final bool criticalStockBadgeEnabled;
  const UserSettings({
    required this.darkThemeEnabled,
    required this.textScale,
    required this.criticalStockBadgeEnabled,
  });

  static double _scaleFromFontSize(String s) => switch (s) {
        'SMALL' => 0.9,
        'LARGE' => 1.15,
        _ => 1.0,
      };
  static String fontSizeFromScale(double v) =>
      v <= 0.9 ? 'SMALL' : (v >= 1.15 ? 'LARGE' : 'NORMAL');

  factory UserSettings.fromJson(Map<String, dynamic> j) => UserSettings(
        darkThemeEnabled: j['darkThemeEnabled'] == true,
        textScale: _scaleFromFontSize('${j['fontSize']}'),
        criticalStockBadgeEnabled: j['criticalStockBadgeEnabled'] != false,
      );
}

// Kategoriler artık sunucudan gelir: st.cats
const catColors = [
  Color(0xFF2D5A47),
  Color(0xFF8FAE4F),
  Color(0xFFD9B873),
  Color(0xFF6FA8B5),
  Color(0xFFB5654A),
  Color(0xFF8A6FA8),
  Color(0xFFCC8A3D),
  Color(0xFF4A6FA5),
  Color(0xFFC27A92),
  Color(0xFF7A7F45),
];

/// Sıraya göre renk. Renkler bitince baştan başlar, kategori bulunamazsa (-1) gri döner.
Color catColor(int i) => i < 0 ? Colors.grey : catColors[i % catColors.length];

/// Bilinen kategorilerin simgesi, sonradan eklenenlerde genel simge.
IconData catIcon(String name) => switch (name) {
      'Ağaçlar' => Icons.park_outlined,
      'Çalılar' => Icons.grass,
      'Döşeme Taşları' => Icons.grid_view_rounded,
      'Sulama' => Icons.water_drop_outlined,
      _ => Icons.category_outlined,
    };

/// Türkçe I/İ harflerini doğru küçültür.
String kucukHarf(String s) =>
    s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

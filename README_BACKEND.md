# MAK PEYZAJ - Backend Bağlantı Rehberi

## Proje yapısı (lib/)
- `config.dart` -> `useMock` ve `baseUrl` (tek ayar dosyası)
- `models.dart` -> `User`, `Product`, `MaintenanceJob`, `UserSettings` (backend JSON dönüşümleri burada)
- `data/repository.dart` -> uygulamanın veriye erişim arayüzü
- `data/mock_repository.dart` -> sahte veri (backend yokken)
- `data/api_repository.dart` -> gerçek REST API (`peyzaj-takip-server` ile tam uyumlu)
- `state.dart` -> uygulama durumu, ayar senkronizasyonu ve yetki kontrolleri
- diğer dosyalar -> ekranlar (`giris`, `iskelet`, `anasayfa`, `stoklar`, `bakim`, `calisanlar`, `ayarlar`, `bildirimler`)

## Backend'e geçiş
1. `config.dart` içinde `useMock = false` yap, `baseUrl` değerini sunucu adresin yap (`http://10.0.2.2:8080/api` emülatör için, `http://localhost:8080/api` masaüstü/web için).
2. Backend (`mimarlik-stok-uygulamasi-backend`) çalıştığında demo hesaplar ve 4 temel kategori otomatik oluşturulur:
   - Yönetici: `admin@makpeyzaj.com` / `admin123`
   - Çalışan: `calisan@makpeyzaj.com` / `1234`, `zeynep@makpeyzaj.com` / `1234`

## Kullanılan Backend API Sözleşmesi (`Authorization: Bearer <token>`)
| İşlem | İstek | Gövde / Cevap |
|---|---|---|
| Giriş | `POST /api/auth/login` | `{email, password}` -> `{token, user:{id, fullName, email, role}}` (`ADMIN` / `STAFF`) |
| Kategoriler | `GET /api/categories?active=true` | `[{id, name, isActive, stockCount, ...}]` |
| Kategori ekle | `POST /api/categories` | `{name}` -> kategori (Admin) |
| Stoklar | `GET /api/stocks?active=true` | `[{id, name, categoryId, categoryName, quantity, minStockLevel, status, ...}]` |
| Stok ekle | `POST /api/stocks` | `{name, categoryId, quantity, minStockLevel, isActive}` (Admin) |
| Stok düzenle | `PUT /api/stocks/{id}` | `{name, categoryId, quantity, minStockLevel, isActive}` (Admin) |
| Stok sil | `DELETE /api/stocks/{id}` | (Admin) |
| Miktar değiştir | `PATCH /api/stocks/{id}/quantity` | `{amount}` (`+1` / `-1` / fark) |
| Kullanıcılar | `GET /api/users` | `[{id, fullName, email, role}]` (Admin, parola dönmez) |
| Kullanıcı ekle | `POST /api/users` | `{fullName, email, password, role}` (Admin) |
| Şifre değiştir | `PUT /api/users/{id}/password` | `{password}` (Admin) |
| Kullanıcı sil | `DELETE /api/users/{id}` | (Admin) |
| Bakım işleri | `GET /api/projects` | `[{id, name, description, scheduledDateTime, status, assignedUserId, assignedUserFullName}]` |
| Bakım ekle | `POST /api/projects` | `{name, description, scheduledDateTime, status, assignedUserId}` (Admin) |
| Bakım durumu | `PATCH /api/projects/{id}/status?status=...` | `PLANNED` / `IN_PROGRESS` / `COMPLETED` |
| Bakım sil | `DELETE /api/projects/{id}` | (Admin) |
| Kullanıcı ayarları | `GET/PATCH /api/settings/me` | `{darkThemeEnabled, fontSize, criticalStockBadgeEnabled}` |
| Stok varsayılanı | `GET/PATCH /api/settings/stock-defaults` | `{defaultMinStockLevel}` (Admin) |

Hata durumunda backend'in `ApiErrorResponse` formatındaki `message` ve `validationErrors` alanları kullanıcıya gösterilir.

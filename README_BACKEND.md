# MAK PEYZAJ - Backend Bağlantı Rehberi

## Proje yapısı (lib/)
- `config.dart` -> `baseUrl` (tek ayar dosyası; uygulama her zaman gerçek backend'e bağlanır, mock katmanı yok)
- `models.dart` -> `User`, `Product`, `MaintenanceJob`, `UserSettings` (backend JSON dönüşümleri burada)
- `data/repository.dart` -> uygulamanın veriye erişim arayüzü
- `data/api_repository.dart` -> gerçek REST API (`peyzaj-takip-server` ile tam uyumlu); kategori adı -> id eşlemesini içeride önbellekler
- `state.dart` -> uygulama durumu, ayar senkronizasyonu ve yetki kontrolleri
- diğer dosyalar -> ekranlar (`giris`, `iskelet`, `anasayfa`, `stoklar`, `bakim`, `calisanlar`, `ayarlar`, `bildirimler`)

## Backend'e bağlanma
1. `config.dart` içindeki `baseUrl` değerini sunucu adresin yap (`http://10.0.2.2:8080/api` emülatör için, `http://localhost:8080/api` masaüstü/web için; `--dart-define=API_URL=...` ile de verilebilir).
2. Backend (`mimarlik-stok-uygulamasi-backend`) çalıştığında demo hesaplar ve temel kategoriler otomatik oluşturulur:
   - Yönetici: `admin@makpeyzaj.com` / `admin123`
   - Çalışan: `calisan@makpeyzaj.com` / `1234`, `zeynep@makpeyzaj.com` / `1234`

## Kullanılan Backend API Sözleşmesi (`Authorization: Bearer <token>`)
| İşlem | İstek | Gövde / Cevap |
|---|---|---|
| Giriş | `POST /api/auth/login` | `{email, password, rememberMe}` -> `{token, user:{id, fullName, email, role}}` (`ADMIN` / `STAFF`). `rememberMe: true` ise token 30 gün, değilse 24 saat geçerli olur. |
| Oturumu doğrula/geri yükle | `GET /api/settings/account` | Mevcut token'la giriş yapmış kullanıcının bilgisini döner; "Beni hatırla" ile saklanan token'ı uygulama açılışında doğrulamak için kullanılır. |
| Kategoriler | `GET /api/categories` | `[{id, name, isActive, stockCount, ...}]` |
| Kategori ekle | `POST /api/categories` | `{name}` -> kategori (Admin) |
| Stoklar | `GET /api/stocks` | `[{id, name, categoryId, categoryName, quantity, minStockLevel, status, ...}]` |
| Stok ekle | `POST /api/stocks` | `{name, categoryId, quantity, minStockLevel}` (Admin) |
| Stok düzenle | `PUT /api/stocks/{id}` | `{name, categoryId, quantity, minStockLevel}` — `quantity` burada **hedef** miktardır (Admin) |
| Stok sil | `DELETE /api/stocks/{id}` | (Admin) |
| Miktar değiştir | `PATCH /api/stocks/{id}/quantity` | `{amount}` — hedef değil, **hareket** miktarı (`+1` giriş / `-1` çıkış) |
| Kullanıcılar | `GET /api/users` | `[{id, fullName, email, role}]` (Admin, parola dönmez) |
| Kullanıcı ekle | `POST /api/users` | `{fullName, email, password, role}` (`ADMIN`/`STAFF`) (Admin) |
| Şifre değiştir | `PUT /api/users/{id}/password` | `{password}` (Admin) |
| Kullanıcı sil | `DELETE /api/users/{id}` | (Admin) |
| Bakım işleri | `GET /api/projects` | `[{id, name, description, scheduledDateTime, status, assignedUserId, assignedUserFullName}]` — `name` ekranda "yer/müşteri", `description` "yapılacak iş" karşılığıdır |
| Bakım ekle | `POST /api/projects` | `{name, description, scheduledDateTime, status, assignedUserId}` (Admin); `status`/`period` gönderilmezse `PLANNED`/`NONE` varsayılır |
| Bakım durumu | `PATCH /api/projects/{id}/status?status=...` (sorgu parametresi, gövde yok) | `PLANNED` / `WAITING` / `IN_PROGRESS` / `COMPLETED` |
| Bakım sil | `DELETE /api/projects/{id}` | (Admin) |
| Kullanıcı ayarları | `GET/PATCH /api/settings/me` | `{darkThemeEnabled, fontSize: SMALL|NORMAL|LARGE, criticalStockBadgeEnabled}` |
| Stok varsayılanı | `GET/PATCH /api/settings/stock-defaults` | `{defaultMinStockLevel}` (Admin) |
| Bildirimler | `GET /api/stock-notifications`, `GET .../unread-count` | `[{id, title, message, isRead, createdAt, categoryName, resolved, ...}]` |
| Bildirim okundu/okunmadı | `PATCH /api/stock-notifications/{id}/read` \| `.../unread` \| `.../read-all` | gövde yok |
| Gösterge paneli | `GET /api/v1/dashboard/summary` | `{activeProductCount, criticalStockCount, ...}` — bazı alanlar backend'de her zaman `null` döner |
| Hasar/fire bildir | `POST /api/v1/stock-logs/damage` | `{productTypeId, quantity, description}` — stoktan OUT hareketi olarak düşer |
| Stok hareket geçmişi | `GET /api/stocks/{id}/movements` | `[{movementType: IN\|OUT\|ADJUSTMENT\|RETURN, quantity, movementDate, description, ...}]` |
| Periyodu durdur | `PATCH /api/projects/{id}/stop-period` | gövde yok (Admin); `period`/`productId` zaten `POST/PUT /api/projects` gövdesinde gönderilir |

Hata durumunda backend'in `ApiErrorResponse` formatındaki `message` ve `validationErrors` alanları kullanıcıya gösterilir.

## Ekran <-> özellik eşlemesi (notlar)
- **Bildirimler** (zil ikonu, `bildirimler.dart`): artık `st.low` yerine gerçek `/api/stock-notifications` geçmişini gösterir; rozet sayısı `unread-count`'tan gelir, okundu/okunmadı değiştirilebilir.
- **Stoklar** (`stoklar.dart`): her üründe "Hasar/fire bildir" (herkes) ve "Hareket geçmişi" (herkes) aksiyonları eklendi; admin'in Düzenle/Sil'i değişmedi.
- **Bakım** (`bakim.dart`): "Bakım ekle" formuna "Tekrarlama" (periyot) ve opsiyonel "İlgili ürün" alanları eklendi; periyodik bir işte durum menüsünden "Periyodu durdur" seçilebilir. Tamamlandığında bir sonraki tekrarı backend otomatik oluşturur.
- **Ana sayfa** (`anasayfa.dart`): "Toplam Ürün"/"Kritik Stok" kartlarındaki alt sayılar artık `/api/v1/dashboard/summary`'den gelir (erişilemezse yerel hesaba döner).
- **Giriş** (`giris.dart`): "Beni hatırla" kutusu işaretlenip giriş yapılırsa token `shared_preferences` ile cihazda saklanır (30 gün geçerli). Uygulama her açılışta (`main.dart`) saklanan token'ı `/api/settings/account` ile sessizce doğrular; geçerliyse kullanıcı giriş ekranına uğramadan içeri alınır, geçersizse veya kutu işaretlenmediyse normal giriş ekranı gösterilir. Çıkış yapınca veya token süresi dolunca saklanan token da silinir.

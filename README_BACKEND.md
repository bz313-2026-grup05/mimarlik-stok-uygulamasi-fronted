# MAK PEYZAJ - Backend Bağlantı Rehberi

## Proje yapısı (lib/)
- `config.dart` -> `baseUrl` (tek ayar dosyası; uygulama her zaman gerçek backend'e bağlanır, mock katmanı yok)
- `models.dart` -> `User`, `Product`, `MaintenanceJob`, `UserSettings` (backend JSON dönüşümleri burada)
- `data/repository.dart` -> uygulamanın veriye erişim arayüzü
- `data/api_repository.dart` -> gerçek REST API (`peyzaj-takip-server` ile tam uyumlu); kategori adı -> id eşlemesini içeride önbellekler
- `state.dart` -> uygulama durumu, ayar senkronizasyonu ve yetki kontrolleri
- `arkaplan.dart` -> Android'de uygulama kapalıyken bildirim denetimi (WorkManager)
- diğer dosyalar -> ekranlar (`giris`, `iskelet`, `anasayfa`, `stoklar`, `bakim`, `calisanlar`, `ayarlar`, `bildirimler`)

## Backend'e bağlanma
1. `config.dart` içindeki `baseUrl` değerini sunucu adresin yap (`http://10.0.2.2:8080/api` emülatör için, `http://localhost:8080/api` masaüstü/web için; `--dart-define=API_URL=...` ile de verilebilir).
2. Demo hesaplar yalnızca backend `SEED_DEMO_DATA=true` ile çalıştırılırsa oluşturulur; şifreler ve ilk yönetici için backend'in belgesine bak.

## Kullanılan Backend API Sözleşmesi (`Authorization: Bearer <token>`)
| İşlem | İstek | Gövde / Cevap |
|---|---|---|
| Giriş | `POST /api/auth/login` | `{email, password, rememberMe}` -> `{token, user:{id, fullName, email, role}}` (`ADMIN` / `STAFF`). `rememberMe: true` ise token 30 gün, değilse 24 saat geçerli olur. Art arda 5 hatalı denemeden sonra `429`. |
| Oturumu doğrula/geri yükle | `GET /api/settings/account` | Mevcut token'la giriş yapmış kullanıcının bilgisini döner; "Beni hatırla" ile saklanan token'ı uygulama açılışında doğrulamak için kullanılır. |
| Kategoriler | `GET /api/categories` | `[{id, name, isActive, stockCount, ...}]` |
| Kategori ekle | `POST /api/categories` | `{name}` -> kategori (Admin) |
| Kategori düzenle / sil | `PUT` / `DELETE /api/categories/{id}` | `{name, description}`; ürünü olan kategori silinemez (`409`) (Admin) |
| Stoklar | `GET /api/stocks` | `[{id, name, categoryId, categoryName, quantity, minStockLevel, status, ...}]` |
| Stok ekle | `POST /api/stocks` | `{name, categoryId, quantity, minStockLevel}` (Admin) |
| Stok düzenle | `PUT /api/stocks/{id}` | `{name, categoryId, minStockLevel, quantity?, expectedQuantity?}` — `quantity` **hedef** miktardır ve yalnızca adet değiştirildiyse gönderilir; `expectedQuantity` ekranda görülen adettir, sunucudaki farklıysa `409` (Admin) |
| Stok sil | `DELETE /api/stocks/{id}` | (Admin) |
| Miktar değiştir | `PATCH /api/stocks/{id}/quantity` | `{amount, expectedQuantity?}` -> stok. `amount` hedef değil **hareket** miktarıdır (`+1` / `-1`). "Yeni adet" `expectedQuantity` ile, "Azalt" onsuz gönderilir |
| Kullanıcılar | `GET /api/users` | `[{id, fullName, email, role, isActive}]` (Admin, parola dönmez) |
| Kullanıcı ekle | `POST /api/users` | `{fullName, email, password, role}` (`ADMIN`/`STAFF`) (Admin) |
| Kullanıcı düzenle | `PUT /api/users/{id}` | `{fullName, email, role}` (Admin) |
| Pasife al / etkinleştir | `PATCH /api/users/{id}/active?active=false` | gövde yok; açık işi olan çalışan pasife alınamaz (`409`) (Admin) |
| Şifre değiştir | `PUT /api/users/{id}/password` | `{password}` — 8-64 karakter, en az bir rakam, boşluksuz (Admin) |
| Kullanıcı sil | `DELETE /api/users/{id}` | (Admin) |
| Bakım işleri | `GET /api/projects` | `[{id, name, description, scheduledDateTime, status, assignedUserId, assignedUserFullName}]` — `name` ekranda "yer/müşteri", `description` "yapılacak iş" karşılığıdır |
| Bakım ekle | `POST /api/projects` | `{name, description, scheduledDateTime, status, assignedUserId}` (Admin); `status`/`period` gönderilmezse `PLANNED`/`NONE` varsayılır |
| Bakım düzenle | `PUT /api/projects/{id}` | işin tüm alanları (Admin) |
| Bakım durumu | `PATCH /api/projects/{id}/status?status=...` (sorgu parametresi, gövde yok) | `PLANNED` / `WAITING` / `IN_PROGRESS` / `COMPLETED`. Admin her işi, çalışan yalnızca kendisine atanmış açık işi değiştirebilir |
| Bakım sil | `DELETE /api/projects/{id}` | (Admin) |
| Kullanıcı ayarları | `GET/PATCH /api/settings/me` | `{darkThemeEnabled, fontSize: SMALL|NORMAL|LARGE, criticalStockBadgeEnabled}` |
| Stok varsayılanı | `GET/PATCH /api/settings/stock-defaults` | `{defaultMinStockLevel}` (Admin) |
| Veritabanı yedeği | `GET /api/backup` | JSON değil `.sql` dosyası döner (Admin). Yükleme adımları backend README'sinde |
| Stok bildirimleri | `GET /api/stock-notifications?limit=5`, `GET .../unread-count` | `[{id, title, message, isRead, createdAt, categoryName, resolved, ...}]` |
| Görev bildirimleri | `GET /api/notifications?limit=5` | `[{id, title, message, type, isRead, insertDateTime}]` — son 5 ve tüm okunmamışlar |
| Bildirimleri okundu yap | `PATCH /api/notifications/read?ids=1,2` | gövde yok (görev ve stok bildirimleri) |
| Gösterge paneli | `GET /api/v1/dashboard/summary` | `{activeProductCount, criticalStockCount, ...}` — bazı alanlar backend'de her zaman `null` döner |
| Hasar/fire bildir | `POST /api/v1/stock-logs/damage` | `{productTypeId, quantity, description}` — stoktan OUT hareketi olarak düşer |
| Stok hareket geçmişi | `GET /api/stocks/{id}/movements` | `[{movementType: IN\|OUT\|ADJUSTMENT\|RETURN, quantity, movementDate, description, ...}]` |
| Periyodu durdur | `PATCH /api/projects/{id}/stop-period` | gövde yok (Admin); `period`/`productId` zaten `POST/PUT /api/projects` gövdesinde gönderilir |

Hata durumunda backend'in `ApiErrorResponse` yanıtındaki `validationErrors` değerleri, yoksa `message` kullanıcıya gösterilir.

## Ekran <-> özellik eşlemesi (notlar)
- **Bildirimler** (zil ikonu, `bildirimler.dart`): görev ve stok bildirimleri tek listede. Okunmuş olsa da son 5 bildirim ve tüm okunmamışlar görünür; panel kapanınca okundu sayılır.
- **Gün sonu stok raporu**: backend her gün 20:00'de (`STOCK_REPORT_TIME`) yöneticilere `GENERAL` tipinde bildirim gönderir; dokununca Stoklar açılır.
- **Stoklar** (`stoklar.dart`): adet doğrudan girilebilir veya azaltılabilir; "Hasar/fire bildir" ve "Hareket geçmişi" herkese açıktır. Admin, listeden seçtiği kategoriyi yeniden adlandırabilir veya silebilir.
- **Bakım** (`bakim.dart`): admin iş ekler, düzenler, periyodu durdurur. Çalışan kendisine atanmış açık işin durumunu değiştirir. Günü geçmiş açık işler "Gecikti" etiketi alır, kendiliğinden tamamlanmaz. Periyodik iş tamamlanınca sonraki tekrarı backend oluşturur.
- **Çalışanlar** (`calisanlar.dart`): admin ekler, düzenler, pasife alır. Admin kendi e-postasını değiştirirse yeniden giriş yapması gerekir.
- **Ana sayfa** (`anasayfa.dart`): "Toplam Ürün"/"Kritik Stok" kartlarındaki alt sayılar `/api/v1/dashboard/summary`'den gelir (erişilemezse yerel hesaba döner).
- **Giriş** (`giris.dart`): "Beni hatırla" işaretlenirse token `shared_preferences` ile cihazda saklanır (30 gün geçerli) ve açılışta `/api/settings/account` ile doğrulanır. Sunucu token'ı reddederse (`401`) silinir; sunucuya ulaşılamazsa saklanır ve "Tekrar dene" ekranı gösterilir. Çıkış yapınca silinir.

# MAK PEYZAJ - Backend Bağlantı Rehberi

## Proje yapısı (lib/)
- `config.dart`        -> `useMock` ve `baseUrl` (tek ayar dosyası)
- `models.dart`        -> User, Product, MaintenanceJob (JSON dönüşümleri burada)
- `data/repository.dart`       -> uygulamanın veriye erişim arayüzü
- `data/mock_repository.dart`  -> sahte veri (backend yokken)
- `data/api_repository.dart`   -> gerçek REST API (backend'e bağlanan tek dosya)
- `state.dart`         -> uygulama durumu, yetki kontrolleri
- diğer dosyalar       -> ekranlar (giris, iskelet, anasayfa, stoklar, bakim, calisanlar, ayarlar, bildirimler)

## Backend'e geçiş
1. `config.dart` içinde `useMock = false` yap, `baseUrl` değerini sunucu adresin yap.
2. Uç noktalar farklıysa sadece `data/api_repository.dart` dosyasını düzenle. Ekranlara dokunmana gerek yok.

## Beklenen API (hepsi JSON, giriş hariç `Authorization: Bearer <token>`)
| İşlem | İstek | Gövde / Cevap |
|---|---|---|
| Giriş | `POST /auth/login` | `{username,password}` -> `{token, user:{id,username,name,role}}` (role: `admin` veya `worker`) |
| Ürünler | `GET /products` | `[{id,name,category,quantity,minQuantity}]` |
| Ürün ekle | `POST /products` | `{name,category,quantity,minQuantity}` -> eklenen ürün |
| Ürün düzenle | `PUT /products/{id}` | aynı gövde |
| Ürün sil | `DELETE /products/{id}` | |
| Miktar değiştir | `PATCH /products/{id}/quantity` | `{quantity}` |
| Kullanıcılar | `GET /users` | `[{id,username,name,role}]` (şifre dönme!) |
| Kullanıcı ekle | `POST /users` | `{name,username,password,role}` -> kullanıcı |
| Şifre değiştir | `PUT /users/{id}/password` | `{password}` |
| Kullanıcı sil | `DELETE /users/{id}` | |
| Bakım işleri | `GET /maintenance` | `[{id,site,task,assignee,scheduledAt (ISO 8601),status}]` (status: `planned`, `in_progress`, `done`) |
| Bakım ekle | `POST /maintenance` | `{site,task,assignee,scheduledAt,status}` -> iş |
| Bakım durumu | `PATCH /maintenance/{id}/status` | `{status}` |

Hata durumunda `{ "message": "..." }` dönersen mesaj ekranda aynen gösterilir. Kategori adları: Ağaçlar, Çalılar, Döşeme Taşları, Sulama.

## Güvenlik notu
Uygulamadaki admin/çalışan ayrımı sadece arayüz içindir. Asıl yetki kontrolü **backend'de** yapılmalı:
çalışan rolü ürün ekleyip silememeli, kullanıcı ve bakım yönetemememeli. Şifreler sunucuda hash'lenerek saklanmalı.

## Android ayarları (android/app/src/main/AndroidManifest.xml)
- `<manifest>` içine ekle: `<uses-permission android:name="android.permission.INTERNET"/>`
- Geliştirme sırasında http (https değil) kullanıyorsan `<application ...>` etiketine `android:usesCleartextTraffic="true"` ekle. Yayına çıkarken https kullan ve bunu kaldır.
- Emülatörde `localhost` yerine `10.0.2.2`, gerçek telefonda bilgisayarın IP adresi kullanılır.
- Uygulama adı için aynı dosyada `android:label="MAK PEYZAJ"`.

## Android Studio'da çalıştırma
1. `flutter create makpeyzaj` (veya Android Studio: New Flutter Project, adı `makpeyzaj`)
2. Bu klasördeki `lib/` ve `pubspec.yaml` dosyalarını projeye kopyala (eskilerini sil)
3. Terminal: `flutter pub get` ardından Run
Demo giriş (mock): admin / admin123, calisan / 1234

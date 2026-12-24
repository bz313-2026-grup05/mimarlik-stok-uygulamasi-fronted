# MAK PEYZAJ

Peyzaj işletmesi için stok ve bakım takip uygulaması (Flutter). Sunucu: `mimarlik-stok-uygulamasi-backend`.
Kullanılan API uçları ve ekran eşlemesi: [README_BACKEND.md](README_BACKEND.md).

## Çalıştırma

```
flutter pub get
flutter run                                                   # Android emülatörü -> http://10.0.2.2:8080/api
flutter run --dart-define=API_URL=http://localhost:8080/api   # web / masaüstü
```

Demo hesaplar yalnızca backend `SEED_DEMO_DATA=true` ile çalıştırılırsa oluşturulur.

## Test

```
flutter analyze --no-fatal-infos
flutter test
```

Aynı adımlar GitHub Actions'ta (`.github/workflows/ci.yml`) her PR'da çalışır.

## Android release

1. İmza anahtarını bir kez oluştur ve yedekle (kaybolursa uygulama güncellenemez):
   ```
   keytool -genkey -v -keystore android/makpeyzaj.jks -keyalg RSA -keysize 2048 -validity 10000 -alias makpeyzaj
   ```
2. `android/key.properties` dosyasını oluştur (`.jks` ile birlikte git'e eklenmez):
   ```
   storeFile=makpeyzaj.jks
   storePassword=...
   keyAlias=makpeyzaj
   keyPassword=...
   ```
3. Derle. Adres mutlaka `https` olmalı; uygulama `http` adresini engellemez, şifreler ağda açık gider:
   ```
   flutter build appbundle --dart-define=API_URL=https://sunucu-adresi/api
   ```

`key.properties` yoksa release derlemesi hata verir.
Uygulama kimliği `com.makpeyzaj.app` oldu; eski `com.example.makpeyzaj` sürümü cihazda ayrı bir uygulama olarak kalır, elle kaldırılmalıdır.

## Uygulama kapalıyken bildirim (Android)

"Beni hatırla" ile giriş yapıldığında uygulama kapalıyken de yaklaşık 15 dakikada bir yeni bildirimler denetlenir
ve telefonun bildirim çubuğunda gösterilir. Anlık değildir; pil tasarrufu denetimi geciktirebilir. Uygulama ayarlardan
"durmaya zorlanırsa" yeniden açılana kadar çalışmaz. Çıkış yapınca denetim durur.

## Lisans

Kaynak kod [MIT lisansı](LICENSE) ile sunulur. MAK Peyzaj adı ve logosu ile müşteri verileri bu lisansın kapsamı dışındadır.

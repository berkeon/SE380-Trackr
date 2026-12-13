# Firebase bağlantısı

Firebase, hesapları ve bulut verilerini yöneten Google servisidir. Proje sahibinin Google hesabındaki `se380-trackr` projesi bu uygulama için oluşturuldu. `.firebaserc` bu projeyi seçer. Android bağlantı dosyası olmadan uygulama yerel modda çalışır.

## Mevcut kurulum — 13 Aralık 2026

- Proje: `se380-trackr`, görünen ad: **SE380 Trackr**.
- Plan: **Spark**, ücretli plana geçilmedi. Analytics ve isteğe bağlı Gemini kurulumu kapatıldı.
- Android paket adı: `com.trackr.app`; uygulama kimliği: `1:918724448508:android:04aaaffb7d964cac610779`.
- Bu bilgisayarın debug SHA-1 ve SHA-256 imzaları Firebase'e kaydedildi.
- Authentication: **Email/Password** ve **Google** etkinleştirildi. Google için kullanıcının onayladığı destek adresi tanımlandı.
- Firestore: **Standard**, `(default)` veritabanı, **europe-central2 / Varşova**. Bölge proje sahibince seçildi.
- Repodaki `firestore.rules` kuralları Firebase konsolunda yayınlandı. Başlangıçta açık test kuralları kullanılmadı.
- Google sağlayıcısı etkinleştirildikten sonra indirilen `google-services.json`, `android/app/google-services.json` konumuna yerleştirildi. Proje ve paket kimlikleri doğrulandı; dosya hem Android hem web OAuth istemcilerini içeriyor.
- Henüz gerçek cihazda hesapla uçtan uca giriş/senkron testi yapılmadı.

## Proje sahibinin yapacağı kurulum

1. https://console.firebase.google.com üzerinden bir proje oluştur. Google Analytics bu uygulama için zorunlu değildir.
2. Projeye Android uygulaması ekle. Paket adı tam olarak `com.trackr.app` olmalı.
3. Android debug imzasının SHA-1 ve SHA-256 parmak izlerini Firebase uygulama ayarına ekle. Android klasöründe `./gradlew signingReport` çıktısını kullan. Yayın için yayın imzası ayrıca eklenir; mevcut release yapılandırması hâlâ debug imzası kullanır ve mağaza yayını için hazır değildir.
4. Authentication → Sign-in method altında Email/Password ve Google sağlayıcılarını etkinleştir. Google için destek e-postasını seç.
5. Firestore Database oluştur. Konumu ekipçe seç; canlı sistemde konum değiştirmek kolay değildir. Üretim/kapalı erişim kurallarıyla başla.
6. Sağlayıcılar ve imza bilgileri eklendikten sonra güncel `google-services.json` indirip `android/app/google-services.json` konumuna koy. Google girişinin varsayılan web OAuth istemci kimliği bu dosyadan üretilir. Servis hesabı veya özel anahtar indirmeye gerek yoktur.
7. Firebase CLI ile `firebase login` yap. Repoda `firebase deploy --only firestore:rules --project GERCEK_PROJE_KIMLIGI` komutuyla buradaki kuralları yayınla. Alternatif olarak `firestore.rules` içeriğini Firebase konsolunun Rules ekranına yapıştırıp yayınla. Kodda kuralların bulunması sunucuda aktif oldukları anlamına gelmez.
8. Uygulamayı tamamen yeniden derle: `flutter run`. Yapılandırma ve native paketler için hot reload yeterli değildir.

Gradle Google Services eklentisi yalnız dosya varsa uygulanır. Başlangıçta `Firebase.initializeApp()` Android kaynaklarından yapılandırmayı okur; yapılandırma yoksa uygulama yerel kullanıma izin verir. Diğer platformlar eklenirse resmi FlutterFire CLI ile o platformun yapılandırması da yapılmalıdır.

## Canlı kabul testi

Yerel güvenlik testi (Node 18+ ve Firebase CLI):

```sh
firebase emulators:exec --only firestore --project demo-trackr "node --test test/firestore_rules.test.mjs"
```

Bu test gerçek Firebase'e bağlanmaz. Sahip işlemleri, oturumsuz erişim, farklı kullanıcı erişimi, şema doğrulama, plan geçmişi ve tarih bazlı tamamlanma/geri alma senaryolarını denetler. Emülatör Java 21+ gerektirir.

- A hesabıyla e-posta kaydı yap, doğrulama e-postasını ve şifre sıfırlamayı dene.
- Google ile giriş, kullanıcı iptali ve Google hesabı değiştirmeyi dene.
- A ile alışkanlık oluştur ve tamamla. Aynı A hesabıyla ikinci cihazda anlık görünmesini doğrula.
- Çevrimdışıyken değiştir: bekleyen yazı durumu görünmeli. Yeniden bağlanınca ikinci cihaz güncellenmeli.
- B hesabına geç: A'nın kayıtları hiçbir ekranda görünmemeli; A'nın hatırlatmaları iptal edilmeli.
- Yerel moda dön: önceki SQLite alışkanlıkları görünmeli, A/B bulut verileri görünmemeli.
- Kuralları test et: oturumsuz erişim ve B'nin A yoluna read/create/update/delete denemeleri reddedilmeli. A'nın yalnız kendi yolunda geçerli şemaya sahip işlemleri kabul edilmeli.
- Farklı cihazlarda farklı günlere tamamlanma yazıldığında her ikisinin de korunmasını doğrula.

## Android bildirim testi

Alışkanlığa birkaç dakika sonrasına saat ver. Android 13+ iznini kabul et. Uygulama arka planda ve kapalıyken teslimi kontrol et. İzin reddi, saat düzenleme, alışkanlık silme, hesap değiştirme ve cihaz yeniden başlatmayı ayrı ayrı dene. Bugün tamamlandıktan sonra bugünkü hatırlatma iptal olmalı; sonraki planlı günler kalmalı. Bildirimler enerji tasarrufu nedeniyle gecikebilir. Tam saat alarmı izni istenmez.

## Sınırlar

Firebase proje kotası ve kullanım maliyetleri proje sahibinin konsolundan izlenir. Canlı servis kurulumu ve kural yayını yukarıdaki durum bölümünde kayıtlıdır; ücretli plana geçilmedi. Firestore kuralları erişim sınırıdır; istemcideki filtreler güvenlik kontrolünün yerine geçmez. Cihaz önbelleği şifrelenmiş bir kasa değildir; cihaz ekran kilidi ve işletim sistemi güvenliği ayrıca önemlidir.

Resmi kaynaklar:
- https://firebase.google.com/docs/flutter/setup
- https://firebase.google.com/docs/auth/flutter/federated-auth
- https://firebase.google.com/docs/firestore/manage-data/enable-offline
- https://firebase.google.com/docs/rules/get-started

# SE380 Trackr: Teknik rapor ve sunum rehberi

13 Aralık 2026 | Android alışkanlık takip uygulaması

Bu belge mevcut kodu, bu çalışma sırasında yapılan geliştirmeleri ve önceki doğrulama sonuçlarını açıklar. Bir özelliğin kodda bulunması, gerçek cihazdaki bütün senaryolarının denenmiş olduğu anlamına gelmez. Aşağıdaki durum ayrımı sunumda korunmalıdır.

## 1. Projenin amacı ve mevcut durum

Trackr, kullanıcının belirlediği günlerde alışkanlıklarını takip etmesini, tamamlanmaları işaretlemesini, haftalık ilerlemesini ve serilerini görmesini sağlayan Flutter uygulamasıdır. Hesapsız kullanımda SQLite, hesaplı kullanımda Firebase Authentication ve Firestore kullanılır. Yerel hatırlatmalar ve kalıcı tema tercihi bulunur.

Başlangıçta alışkanlık oluşturma, günlük işaretleme ve temel istatistikler vardı. Düzenleme, bildirim, hesap, bulut verisi, profil ve tema özellikleri eklendi; veri modeli ve istatistik hesapları geliştirildi. Android derleme sorunları giderildi. Gereksinimler ve otomatik testler yazıldı.

**Doğrulanmış sonuç:** Statik analiz temiz; 25 Flutter testi ve Firestore emülatöründeki 7 güvenlik testi başarılı. Firebase yapılandırması dahil Android debug APK derlendi. Bunlar önceki çalışma adımlarının sonuçlarıdır; bu rapor hazırlanırken testler yeniden çalıştırılmadı.

**Henüz tamamlanmayan doğrulama:** Gerçek cihazda Google/e-posta girişinin uçtan uca denenmesi, iki cihaz arasında senkron, bağlantı kesilip gelmesi ve arka plan/yeniden başlatma bildirim teslimi. Uygulama mağazaya hazır üretim sürümü olarak sunulmamalıdır.

## 2. Hocaya 90 saniyelik açılış anlatımı

“Trackr, Android için geliştirdiğimiz bir alışkanlık takip uygulaması. Kullanıcı alışkanlığına isim, renk, tekrar günleri ve isteğe bağlı hatırlatma saati belirliyor. Bugünün görevlerini tamamlayabiliyor ve istatistiklerini görebiliyor. İsim veya gün planı değiştiğinde geçmiş tamamlanmalar silinmiyor.

Ekranları veri saklama kodundan ayırdık. HabitStore uygulama durumunu yönetiyor; ortak repository arayüzünün SQLite ve Firestore uygulamaları var. Hesapsız kullanım cihazda kalıyor, giriş yapan kullanıcının verileri kendi Firebase UID yolu altında saklanıyor. Firestore kuralları başka bir kullanıcının erişimini sunucuda reddediyor.

İstatistiklerde oluşturulmadan önceki günleri ve gelecek günleri hesaba katmıyoruz. Plansız günler seriyi bozmuyor. Güncel seri ile geçmişteki en uzun seriyi ayrı hesaplıyoruz. Bu davranışları otomatik testlerle doğruladık. Statik analiz, 25 Flutter testi, 7 güvenlik testi ve debug APK derlemesi başarılı. Gerçek cihazdaki giriş, çoklu cihaz senkronu ve bildirim teslimi için ayrıca uçtan uca doğrulama yapmamız gerekiyor.”

Bu metin ezberden okunmak yerine uygulamadaki ekranlar ve ilgili kod parçalarıyla açıklanmalıdır.

## 3. Yapılan değişiklikler

### Derleme ve proje kurulumu

İlk ekranda Flutter sınıflarının çözümlenememesi bağımlılık çözümleme durumuyla ilişkiliydi; paketler alındı. Sonraki hata Android modülünde kotlin/ compilerOptions / jvmTarget tanımlarının çözümlenememesiydi. Proje builtInKotlin=false kullanırken uygulama modülünde Kotlin Android eklentisi eksikti. org.jetbrains.kotlin.android eklendi ve derleme doğrulandı. Java hedefi 17; bildirim kütüphanesi için desugaring yapılandırıldı.

Firebase için Google Services eklentisi ve Android yapılandırması bağlandı. google-services.json varsa eklenti uygulanıyor. Native yapılandırma değişikliğinden sonra uygulama tamamen durdurulup yeniden başlatılmalı; hot reload yeterli değildir. Mevcut debug imzası mağaza yayını için nihai yayın anahtarı değildir.

### Alışkanlık yönetimi ve kullanıcı deneyimi

- İsim, tekrar günleri, renk ve hatırlatma saati düzenlenebilir. Kayıt kimliği ve tamamlanmalar korunur.
- Today görünümü bugünün planını; All habits bütün alışkanlıkları gösterir. Bugün planlanmayan kayıt da düzenlenebilir.
- Silme açık onay ister. İlgili geçmiş ve bildirim planı birlikte güncellenir.
- İsim 1-100 karakter, en az bir gün ve geçerli renk/saat gerekir. Boşluklardan oluşan isim kabul edilmez.
- Form kaydı sürerken tekrar gönderim, aynı alışkanlığın işlemi sürerken tekrar işaretleme engellenir.
- Hatalar kullanıcıya gösterilir; uygun yerlerde yeniden deneme bulunur.
- Gün değişimi periyodik kontrolle, uygulamaya dönüş ise yaşam döngüsü gözlemcisiyle ele alınır.

### Hesap, profil ve tema

E-posta/şifre kaydı ve girişi, Google girişi, şifre sıfırlama ve doğrulama e-postası akışları eklendi. Profilde kimlik, doğrulama ve senkron durumu gösterilir. Bekleyen bulut yazıları varken isteğe bağlı çıkış engellenir. Sistem/açık/koyu tema tercihi SharedPreferences ile saklanır. Profil fotoğrafı yükleme, hesap silme ve profil adı düzenleme bu sürümün kapsamı değildir.

## 4. Mimariyi nasıl anlatacağız?

Akış: Ekran -> HabitStore -> HabitRepository -> SQLite veya Firestore.

- Ekranlar formu, listeyi ve kullanıcı etkileşimini yönetir.
- HabitStore, ChangeNotifier tabanlı durum yönetimi yapar; repository akışını dinler, işlemleri ve türetilen istatistikleri sunar.
- HabitRepository; watch, save, remove, setDone ve dispose sözleşmesini tanımlar.
- HabitDb yerel SQLite uygulamasıdır. CloudHabitRepository hesap sahibinin Firestore verisini yönetir.
- HabitStatistics saf hesaplama sınıfıdır. Saat açık parametre olduğu için tarih senaryoları deterministik test edilir.
- AuthService, ReminderService ve AppSettings ayrı sorumluluklar taşır.

Bu ayrımın faydası, ekranların SQL veya Firestore sorgusu bilmemesi ve iş kurallarının ayrı test edilebilmesidir. Küçük proje için ChangeNotifier yeterli görülmüştür; bir durum yönetimi kütüphanesinin kullanılması tek başına mimari kalite sağlamaz.

**Önemli ayrım:** SQLite ile Firestore arasında bizim yazdığımız çift yönlü senkron motoru yoktur. Yerel mod SQLite kullanır; hesap modu Firestore kullanır. Hesap modunun çevrimdışı davranışını Firestore SDK önbelleği sağlar. Yerel kayıtlar hesaba otomatik aktarılmaz.

Oturum değiştiğinde uygulama anahtarı değişerek eski gezinme durumu sıfırlanır. Önceki store, repository dinleyicileri ve bildirim sahipliği kapatılır. Bu, önceki kullanıcının açık düzenleme ekranının yeni hesapta kalmasını önler. Firestore'un cihazdaki önbelleğinin fiziksel olarak silindiği iddia edilmemelidir.

### Kod haritası

- lib/main.dart: Firebase başlangıcı, oturum/yerel mod seçimi, tema ve ana ekranlar.
- lib/models/habit.dart: kimlik, tarihler, gün maskesi, plan geçmişi ve düzenleme davranışı.
- lib/data/habit_repository.dart ve cloud_habit_repository.dart: ortak sözleşme ve bulut erişimi.
- lib/db/habit_db.dart: SQLite şeması, migration ve yerel veri akışı.
- lib/state/habit_store.dart: durum, işlemler, hatalar ve yenileme.
- lib/services/habit_statistics.dart: haftalık oran ve seri hesapları.
- lib/services/auth_service.dart ve reminder_service.dart: giriş ve yerel bildirimler.
- lib/screens/: giriş, liste, oluşturma/düzenleme, istatistik ve profil arayüzleri.
- firestore.rules: sunucu erişim ve veri doğrulama kuralları.
- docs/requirements.md: H01-H18 kullanıcı hikayeleri ve kabul koşulları.

## 5. Veri modeli ve SQLite geçişi

Habit; String id, name, colorIndex, daysMask, createdOn, isteğe bağlı reminderMinutes ve etkili tarih -> gün maskesi geçmişi tutar. Yeni kimlikler güvenli rastgele 128 bit değerden üretilir. Kimlik rastgeleliği erişim yetkisi yerine geçmez.

Günler yedi bitlik tamsayıyla temsil edilir: pazartesi bit 0, pazar bit 6. Her gün 127, hafta içi 31 değeridir. Bir günün seçili olması, o tarihteki maske ile 1 << (weekday-1) değerinin bit düzeyinde VE sonucunun sıfırdan farklı olmasıyla bulunur.

createdOn, alışkanlığın var olmadığı geçmiş günlerde görev sayılmasını engeller. Gün planı düzenlenince bugünden geçerli yeni maske kaydedilir; önceki günler eski planla değerlendirilir. Aynı gün birden fazla düzenlemede son maske o günün tamamına uygulanır; saat düzeyinde plan geçmişi tutulmaz.

SQLite sürüm 1'den 2'ye geçişte eski sayısal kimlikler legacy-N biçimine çevrilir. Alışkanlık ve tamamlanmalar yeni şemaya aktarılır. Eski sürüm oluşturulma tarihi tutmadığı için ilk tamamlanma tarihi, yoksa geçiş günü başlangıç kabul edilir. Bu bir tahmindir; kaydedilmemiş gerçek tarih geri getirilemez.

Yerel habits tablosunun anahtarı metindir. completions tablosunda (habit_id, date) birleşik anahtarı aynı günün tekrar kaydını engeller. Foreign key ve ON DELETE CASCADE, alışkanlık silindiğinde bağlı tamamlanmaları kaldırır. SQL değerleri parametrelerle geçirilir. Migration ve veri korunması veritabanı testleriyle kontrol edildi.

## 6. İstatistikler: en çok sorulabilecek iş kuralları

Hafta pazartesi başlar. Haftalık oran = bugüne kadar tamamlanan uygun görev sayısı / bugüne kadar planlanmış uygun görev sayısı. Gelecek günler ve oluşturulmadan önceki günler paydaya girmez. Payda sıfırsa sonuç sıfırdır. Bu, alışkanlık yüzdelerinin basit ortalaması değildir; toplam görevler üzerinden ağırlıklıdır.

Örnek: Cuma oluşturulan günlük alışkanlık cuma tamamlandıysa, cuma günü oran 1/1 = %100 olur. Pazartesi-perşembe için ceza verilmez. Cumartesi henüz gelmediyse o da sayılmaz.

Güncel seri geriye doğru yürür: plansız günler atlanır; tamamlanan planlı gün sayılır; bugün henüz tamamlanmadıysa seri hemen bozulmaz; önceki bir planlı gün eksikse yürüyüş durur. En uzun seri geçmişi ileri doğru tarar ve en büyük kesintisiz sayıyı saklar. Böylece güncel seri 1 olsa bile eski rekor 3 kalabilir. Önceki 400 günlük yapay sınır kaldırıldı.

Örnek: Günlük alışkanlık salı, çarşamba, perşembe tamamlanmış; cuma kaçırılmış; cumartesi tamamlanmışsa cumartesi güncel seri 1, en uzun seri 3'tür. Sadece hafta içi planlanan alışkanlıkta hafta sonu boşluğu seriyi bozmaz.

Hesaplama cihazın yerel takvim gününü temel alır. Tarih artırma/azaltma takvim kurucularıyla yapılır; her günü sabit 24 saat varsaymaktan kaçınılır. Cihaz saatinin doğruluğu sunucudan zorlanmaz; uygulama hileye dayanıklı bir yarışma sistemi değildir.

## 7. Firebase Authentication ve kurulum

Firebase projesi se380-trackr, Android paket adı com.trackr.app olarak bağlandı. Firestore Standard veritabanı, kullanıcı onayıyla Avrupa/Varşova (europe-central2) bölgesinde oluşturuldu. Spark planı kullanıldı; ücretli plana yükseltme yapılmadı. E-posta/şifre ve Google sağlayıcıları etkinleştirildi; debug SHA sertifika izleri kaydedildi. Kullanıcının indirdiği google-services.json uygulama modülüne eklendi.

E-posta/şifre kimlik doğrulamasını Firebase SDK yürütür. Parola SQLite'a veya Firestore alışkanlık verisine yazılmaz. Google girişi Google hesabından kimlik bilgisi alır ve Firebase oturumu açar. OAuth akışını ya da token doğrulama sunucusunu kendimiz yazmadık. Hesap yolu e-postaya göre değil Firebase UID'ye göre belirlenir.

Kayıtta uygulama en az sekiz karakter ve şifre tekrarını kontrol eder. Doğrulama e-postası gönderilir; gönderim başarısızsa tekrar istenebilir. Mevcut Firestore kuralları e-posta doğrulanmış olmasını şart koşmaz. Dolayısıyla “doğrulanmamış hesap veri yazamaz” denmemelidir. Şifre sıfırlama yanıtı hesap varlığını açıkça ilan etmez.

Resmî başvuru: https://firebase.google.com/docs/auth/flutter/federated-auth

## 8. Bulut verisi, çevrimdışı kullanım ve çakışma

Yol: users/{uid}/habits/{habitId}. Alışkanlık bilgileriyle birlikte completions alanında tarih -> true haritası tutulur. Firestore snapshot akışı ekranı günceller. pendingWrites ve fromCache bilgileri yerel bekleyen işlem ile sunucudan doğrulanmış veriyi ayırt etmeye yardımcı olur.

Tamamlama bütün haritayı yeniden yazmak yerine ilgili tarih alanını günceller. Farklı günlerin eşzamanlı yazıları birbirini ezmez; aynı günün aynı alanı veya aynı metadata alanı değişirse son sunucu yazısı kazanır. Bu çözüm çakışmasız veri tipi veya bütün düzenlemeleri otomatik birleştiren sistem değildir. Düzenleme update kullandığından silinmiş belgeyi kendiliğinden yeniden oluşturmaz.

Çevrimdışıyken SDK, önbellekteki veriyi gösterebilir ve yazıyı bekletebilir. İşlemin yerelde kuyruğa alınması sunucu tarafından kabul edildiği anlamına gelmez. Yetki reddi/hata akıştan gösterilir ve sunucu görüntüsüyle uzlaştırılır. Yeni cihaz internete hiç bağlanmadan daha önce önbelleğe alınmamış hesabın bütün verisini indiremez.

Geçmişin tek belge içindeki haritalarda tutulması küçük proje için basittir; uzun kullanımda belge boyutu ve okuma maliyetleri değerlendirilmelidir. Kurallardaki 10.000 kayıt sınırı bir uygulama doğrulama kararıdır; bu sayıya kadar her durumda belge boyutunun yeterli olacağını garanti etmez. Büyümede tarih başına alt belgeler düşünülebilir.

Resmî başvuru: https://firebase.google.com/docs/firestore/manage-data/enable-offline

## 9. Güvenlik ve GitHub API anahtarı uyarısı

Arayüzde kendi kayıtlarını göstermek tek başına güvenlik sağlamaz. firestore.rules sunucuda request.auth != null ve request.auth.uid == uid koşullarını arar. Oturumsuz kullanıcı ve başka UID kendi yolu dışında okuma, sorgu ve yazma yapamaz. Diğer yollar varsayılan olarak kapalıdır.

Kurallar ayrıca izin verilen alanları ve türlerini, isim uzunluğunu, renk/gün/saat aralıklarını kontrol eder; createdOn değişimini engeller. Tamamlama güncellemesinde en fazla bir tarih alanının değişmesine, metadata güncellemesinde sınırlı alanlara ve plan geçmişinin korunmasına izin verir. Tarih denetimi biçimseldir; her takvim gününün gerçekliğini veya kullanıcının gerçekten alışkanlığı yaptığını kanıtlamaz. Kurallar canlı Firebase'e yayımlandı; davranışları yerel emülatörde test edildi.

GitHub, google-services.json içindeki Google API anahtarını “secret detected” olarak işaretledi. Bu dosya Firebase istemci yapılandırmasıdır; yönetici servis hesabı özel anahtarı değildir. Firebase'e göre yalnız uygun Firebase servislerine kısıtlı API anahtarları gizli parola gibi değerlendirilmez. Bununla birlikte anahtarın başka Google Cloud servislerinde kullanılabilirliği ve kısıtlamaları kontrol edilmelidir. Bu rapor anında gerçek anahtar kısıtlamaları henüz doğrulanmadı; uyarının güvenle kapatıldığı iddia edilemez.

Dosyayı son commit'ten silmek eski Git geçmişinden kaldırmaz. Gerçek gizli anahtar sızıntısında geçersiz kılma/yenileme gerekir; burada önce anahtarın kapsamı belirlenmelidir. Kimlik doğrulama, kurallar, kota ve gerekirse App Check ayrı korumalardır. App Check zorunluluğu bu sürümde kurulmadı. Rapor tam API anahtarını veya kişisel destek e-postasını içermez.

Resmî kaynaklar: https://firebase.google.com/docs/projects/api-keys ve https://firebase.google.com/docs/rules/get-started

## 10. Yerel hatırlatmalar

Bildirimler Firebase push mesajı değildir; flutter_local_notifications ile cihazda planlanır. Saat, gece yarısından itibaren dakika olarak saklanır. timezone ve cihazın IANA saat dilimi kullanılarak seçili hafta günleri için tekrar oluşturulur. Bugün tamamlanan alışkanlığın bugünkü bildirimi atlanır. Düzenleme, silme, gün/oturum değişimi ve uygulamaya dönüşte planlar yeniden değerlendirilir.

Android bildirim izni kullanıcı hatırlatmayı açarken istenir. Boot/update alıcıları manifestte tanımlıdır; işlem kuyruğu ve sahiplik kontrolü eski hesabın bildirimleri yeniden oluşturmasını engellemeyi amaçlar. Kilit ekranı görünürlüğü private olarak ayarlanmıştır.

Planlama inexactAllowWhileIdle kullanır; tam dakika garantisi ve exact alarm izni yoktur. Android pil optimizasyonu, izinler ve üretici davranışı teslimi etkileyebilir. Yeniden başlatma alıcısının tanımlı olması, fiziksel cihazda yeniden başlatma testinin geçtiği anlamına gelmez.

Paket başvurusu: https://pub.dev/packages/flutter_local_notifications/versions/19.5.0

## 11. Test kanıtları ve sınırlar

- streak_test.dart: 11 test. Seri, rekor, plansız gün, tarih sınırları, uzun geçmiş ve plan değişiklikleri.
- database_test.dart: 3 test. Eski şemadan geçiş, geçmişin korunması/düzenleme/yeniden açma ve dinleme yaşam döngüsü.
- habit_flows_test.dart: 6 test. Durum yönetimi, hızlı tekrar işlem, hata/yeniden deneme ve form/liste davranışları.
- reminder_test.dart: 3 test. Sonraki tekrar, tamamlanan günün atlanması ve saat dilimi/yaz saati hesapları. İşletim sistemi bildirim teslimini test etmez.
- settings_test.dart: 1 test. Tema tercihinin saklanması.
- widget_test.dart: 1 mevcut gün maskesi testi. Dosya adı widget olsa da bu test tek başına ekran entegrasyon kanıtı değildir.
- firestore_rules.test.mjs: 7 test. Sahip CRUD/sorgu, oturumsuz ve farklı hesap erişiminin reddi, şema, değişmez alanlar, tarih güncellemeleri ve kapalı yollar.

Toplam 25 Flutter testi ve 7 güvenlik testi başarılıdır. Önceden bir Flutter testi vardı; mevcut toplamın 25 olması 25 yeni test yazıldığı anlamına gelmez. Kapsama yüzdesi ölçülmedi.

Güvenlik testleri yerel Firestore emülatöründe demo-trackr projesine yönelir. Test kimlikleri ve yönetici seeding yetkisi yalnız emülatör içindir; üretim kimlik doğrulamasını atlamaz. Önceki çalışmada resmî emülatör JAR'ı ve Node test çalıştırıcısı kullanıldı. Firebase CLI kurulu olduğu varsayılmamalıdır.

Tekrar doğrulama: flutter analyze; flutter test; flutter build apk --debug. Firebase CLI bulunan ortamda güvenlik testi için firebase emulators:exec --only firestore --project demo-trackr "node --test test/firestore_rules.test.mjs" kullanılabilir. Emülatör güncel Java 21+ gerektirirken Android derleme Java 17 kullanabilir; bunlar ayrı çalıştırma ortamlarıdır.

Üretilmiş debug APK: build/app/outputs/flutter-apk/app-debug.apk. Derleme başarısı, uygulama içi bütün giriş ve bildirim akışlarının geçtiğini kanıtlamaz. CI, yük testi, kapsamlı güvenlik denetimi ve mağaza yayını yapılmadı.

## 12. Sekiz dakikalık demo akışı

1. İlk dakika: Amaç, yerel/hesap modu ve kapsamı anlatın. Otomatik test sonucunu ve doğrulanmamış cihaz adımlarını belirtin.
2. İkinci dakika: Yerel modda alışkanlık oluşturun; isim, renk ve gün seçimini gösterin. Boş isim ve çift kayıt korumasını açıklayın.
3. Üçüncü dakika: Bugünkü alışkanlığı tamamlayın ve geri alın. Today / All habits ayrımını gösterin.
4. Dördüncü dakika: Aynı alışkanlığı düzenleyin. Kimliğin ve geçmişin korunduğunu, gün değişiminin bugünden etkili olduğunu açıklayın.
5. Beşinci dakika: İstatistik ekranını açın. Haftalık paydayı ve güncel/en uzun seri farkını örnekle anlatın. Canlıda geçmiş gün üretmek yerine deterministik test senaryosunu gösterin.
6. Altıncı dakika: Tema ve profil ekranını gösterin. Giriş demosunu ancak cihazda önceden başarılı prova yapıldıysa çalıştırın.
7. Yedinci dakika: UID yolunu ve güvenlik testlerini gösterin. İki cihaz senkronunu ancak iki cihazla prova yapıldıysa canlı gösterin; aksi halde mimari açıklamasıyla sınırlayın.
8. Son dakika: Hatırlatma ayarını gösterin; tam dakika garantisi vermeyin. Sınırları ve sonraki işleri söyleyin.

Sunum öncesi interneti, emülatör/cihaz Google hesabını, bildirim iznini ve test hesaplarını hazırlayın. Ekranda parola veya tam API anahtarı göstermeyin. Canlı Firebase verisini silen bir test çalıştırmayın. Test hesaplarını gerçek kişisel bilgilerle doldurmayın.

## 13. Hocanın sorabileceği sorular ve cevaplar

### 1. Neden Flutter?

Tek Dart kod tabanında arayüz geliştirmek ve hızlı yinelemek için. Mevcut teslim Android hedeflidir; diğer platformlarda çalıştığını test etmeden çoklu platform desteği iddia etmiyoruz.

### 2. Neden iki veritabanı var?

Hesapsız kullanıcıya cihazda kullanım, hesaplı kullanıcıya bulut verisi sunuyoruz. Aynı kaydı iki veritabanında eşzamanlı tutmuyoruz. Geçişte otomatik taşıma kapsam dışı.

### 3. Repository neden gerekli?

Ekranın depolama teknolojisine bağımlılığını azaltıyor. Ortak sözleşme sayesinde store yerel veya bulut uygulamasıyla çalışabiliyor.

### 4. Durum yönetimini nerede yaptınız?

HabitStore/ChangeNotifier içinde. Ekranlar değişiklikleri dinliyor. Kalıcı tema ayarı AppSettings'te; auth akışı ayrı serviste.

### 5. Günleri neden liste yerine sayı tuttunuz?

Yedi gün sabit bir küme. Bit maskesi kompakt saklama ve basit üyelik kontrolü sağlıyor. Bunun okunabilirliğini model metotlarıyla koruyoruz.

### 6. Gün planını değiştirince eski istatistik bozulur mu?

Etkili tarihli plan geçmişi geçmiş günlerin eski planını koruyor. Aynı gün içindeki son düzenleme bütün gün için geçerli; saatlik sürümleme yok.

### 7. Bugün yapmadığım alışkanlık seriyi neden hemen sıfırlamıyor?

Bugün henüz bitmediği için. Önceki planlı gün kaçırılmışsa seri bozuluyor. Bu açık bir ürün kuralı ve test senaryosu.

### 8. Haftalık yüzde neden gelecek günleri saymıyor?

Henüz yapılması beklenmeyen görevle kullanıcıyı cezalandırmamak için. Oluşturulma tarihinden önceki günler de aynı nedenle dışarıda.

### 9. Eski verilerin oluşturulma tarihini nasıl buldunuz?

Kesin olarak bulamadık. Eski veri modelinde yoktu. İlk tamamlanma veya geçiş günü kullanıldı; bunun tahmin olduğunu belgeliyoruz.

### 10. Aynı gün iki kez işaretlenirse?

Arayüzde işlem kilidi, SQLite'ta birleşik anahtar ve bulutta tarih alanı aynı gün için tek durum tutuyor. Farklı cihazda aynı güne çelişkili yazıda son sunucu yazısı kazanır.

### 11. İnternet yoksa kayıt kaybolur mu?

Yerel mod internete ihtiyaç duymaz. Hesap modunda SDK bekleyen yazıları önbellekte tutabilir. Sunucunun kabulü ayrıca izlenir; her hata veya cihaz kaybında veri garantisi verdiğimizi söylemiyoruz.

### 12. Başka kullanıcının UID'sini yazarsam verisini alır mıyım?

Kurallar oturum UID'siyle yol UID'sini karşılaştırdığı için reddedilir. Bunun oturumsuz/farklı hesap senaryolarını emülatörde test ettik.

### 13. API anahtarı GitHub'daysa bütün veriler açık mı?

Bu sonuç çıkmaz. Firebase istemci anahtarı ile yönetici özel anahtarı farklıdır. Veri erişimi auth ve kurallarla korunur; API anahtarının servis kısıtlamaları da ayrıca kontrol edilmelidir. Mevcut GitHub uyarısının bu kısmı henüz doğrulanmadı.

### 14. Parolaları nasıl şifreliyorsunuz?

Parola saklama altyapısını biz yazmadık; Firebase Authentication kullanıyoruz. Uygulama veritabanına parola kaydetmiyoruz. Bilmediğimiz sunucu içi algoritmayı kendimiz uygulamış gibi anlatmıyoruz.

### 15. Google girişi ile e-posta girişi aynı şey mi?

Giriş sağlayıcıları farklı, uygulamanın kullandığı oturum Firebase kullanıcısına bağlanıyor. Hesap birleştirme/sağlayıcı bağlama için özel bir ürün akışı geliştirmedik.

### 16. E-posta doğrulaması zorunlu mu?

Hayır. Doğrulama gönderiliyor ve durum gösteriliyor; kuralların veri erişim koşulu doğrulanmış e-posta değil oturum UID'si.

### 17. Bildirimler sunucudan mı geliyor?

Hayır, yerel Android bildirimleri. Push altyapısı veya Cloud Functions kurulmadı. Tekrar günleri ve cihaz saat dilimine göre planlanıyor.

### 18. Bildirim neden tam saatte gelmeyebilir?

Inexact planlama ve Android pil/arka plan politikaları nedeniyle. İzin ve fiziksel cihaz teslimi ayrıca test edilmelidir.

### 19. Tema nasıl korunuyor?

Sistem/açık/koyu tercihi SharedPreferences'ta; MaterialApp bunu uyguluyor. Hesaba bağlı bir bulut tema ayarı değildir.

### 20. Hangi testler gerçek güvenliği ölçüyor?

Firestore emülatörü sunucu kurallarının beklenen izin/red davranışını kontrol ediyor. Bu, kapsamlı sızma testi veya üretimdeki bütün servislerin güvenlik denetimi değildir.

### 21. Uygulama büyürse ne değişir?

Tamamlanma haritaları tarih belgelerine ayrılabilir, sorgular sayfalanabilir ve performans ölçülebilir. Şu an bütün ölçeklerde verimli olduğunu iddia etmiyoruz.

### 22. En önemli teknik hata neydi?

Android Kotlin eklentisi/yapılandırma uyumsuzluğu derlemeyi engelliyordu. Veri tarafında güncel seriyle geçmiş rekorun ayrılması ve haftalık paydanın doğru kurulması önemliydi. İlgili kod ve testle gösteriyoruz.

### 23. Tamamlandı derken neyi kastediyorsunuz?

Planlanan özelliklerin kodu ve otomatik doğrulaması büyük ölçüde hazır. Gerçek cihaz uçtan uca senaryoları, anahtar kısıtlaması incelemesi ve yayın hazırlığı ayrı kalan işler.

### 24. Yapay zekâ kullandınız mı?

Evet; kod geliştirme, hata çözme, test ve dokümantasyonda yapay zekâ desteği kullanıldı. Proje kararları ve hesap izinleri kullanıcı tarafından verildi. Ekibin görevi kodu anlamak, cihazda doğrulamak ve dersin varsa kullanım/beyan kurallarına uymaktır. Yapılmamış bir işi kendi elle yazımımız gibi anlatmamalıyız.

## 14. Kalan işler ve önerilen sıra

1. GitHub uyarısındaki anahtarın API/uygulama kısıtlamalarını ve etkin servisleri incelemek. Sonuca göre kısıtlamak veya gerekiyorsa yenilemek; kontrol etmeden uyarıyı kapatmamak.
2. Cihazda e-posta kaydı/giriş/sıfırlama, Google giriş/çıkış ve A/B hesap izolasyonunu prova etmek.
3. İki cihazla senkron, çevrimdışı yazma, tekrar bağlantı ve sunucu reddi durumlarını denemek.
4. Bildirim izin reddi, arka plan, yeniden başlatma, saat dilimi ve gün değişimini cihazda doğrulamak.
5. Yayın gerekiyorsa yayın imzası, release yapılandırması, gizlilik metni ve hesap silme gereksinimlerini ayrıca planlamak.

Otomatik yerel-bulut taşıma, hesap silme, profil düzenleme, App Check, e-posta doğrulamasını zorunlu kılma ve büyük geçmişler için veri modelini değiştirme olası sonraki geliştirmelerdir. Bu öneriler uygulanmış özellik diye sunulmamalı; kapsam kararı alınmalıdır.

GitHub Desktop'taki “Author identity unknown” ise ayrı bir Git yapılandırma hatasıdır. Commit yazar adı/e-posta ayarı eksiktir; kod kaybı anlamına gelmez. GitHub Desktop File > Options > Git bölümünde kimlik ayarlanarak tekrar commit denenebilir. Sonraki API anahtarı uyarısı uzak depoda bir commit tarandığını gösterir; bu rapor yeni commit veya push yapmamıştır.

## 15. Sunum öncesi öğrenme kontrolü

Ekipte sunacak herkes bir alışkanlığın ekrandan depoya gidişini, UID güvenlik koşulunu, bit maskesi örneğini, haftalık yüzde hesabını, seri/rekor farkını ve çevrimdışı kuyruğun sunucu onayından farkını kendi cümleleriyle açıklayabilmelidir. Kodda bu noktaları bulup kısa bir senaryo üzerinden izlemek, bütün dosyaları ezberlemekten daha yararlıdır.

Teknik terimler: UID kullanıcı kimliği; repository depolama sözleşmesi; migration şema geçişi; snapshot veri değişim görüntüsü; pending write sunucu onayı bekleyen yazı; streak ardışık planlı tamamlanma serisi; OAuth dış kimlik sağlayıcıyla giriş protokolü; yerel bildirim cihazda zamanlanan bildirimdir.

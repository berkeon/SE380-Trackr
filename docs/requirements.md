# Trackr — SE380 kullanıcı hikayeleri ve kabul koşulları

Bu belge uygulamanın mevcut kapsamını tanımlar. Android hedeflenir. Arayüzün mevcut dili İngilizcedir.

| Kimlik | Kullanıcı hikayesi | Kabul koşulları |
|---|---|---|
| H01 | Kullanıcı olarak alışkanlık oluşturmak istiyorum. | 1–100 karakterlik, boş olmayan isim; beş renkten biri; en az bir tekrar günü gerekir. Kayıt sürerken tekrar gönderim engellenir. |
| H02 | Bugün yapmam gerekenleri ve ilerlememi görmek istiyorum. | Yalnız bugüne planlanan alışkanlıklar ve tamamlanan/toplam sayısı gösterilir. Boş durum açıklanır. |
| H03 | Tamamladığım alışkanlığı işaretlemek veya geri almak istiyorum. | Aynı alışkanlık ve tarihte tek tamamlanma bulunur. İşlem sürerken aynı kayıt tekrar değiştirilemez. |
| H04 | İsim, gün, renk ve hatırlatma saatini düzenlemek istiyorum. | Mevcut değerler açılır; kimlik ve tamamlanma geçmişi korunur. Gün değişiklikleri bugünden itibaren geçerlidir. |
| H05 | Bugün planlanmayan alışkanlıkları da yönetmek istiyorum. | All habits görünümünde tüm alışkanlıklar düzenlenir veya silinir. Bugüne planlanmamış bir alışkanlık bugün tamamlanamaz. |
| H06 | Alışkanlığı ve geçmişini silmek istiyorum. | Açık onay istenir. Silme tamamlanma geçmişini de kaldırır; yerel hatırlatmalar yeniden hesaplanır. |
| H07 | Seçilen günlerde belirlediğim saatte hatırlatılmak istiyorum. | İsteğe bağlıdır; Android bildirim izni yalnız etkinleştirirken istenir. Reddedilirse açıklama gösterilir. Silme, düzenleme ve hesap değişimi planları yeniler. Bugün tamamlanan alışkanlık için bugünkü bildirim atlanır. |
| H08 | Haftalık ilerlememi görmek istiyorum. | Hafta pazartesi başlar. Yüzde yalnız bugüne kadarki, oluşturulma tarihi ve o tarihteki gün planına uygun görevleri kapsar. Gelecek günler paydaya girmez. |
| H09 | Güncel serimi ve geçmiş rekorumu görmek istiyorum. | Plansız günler seriyi bozmaz. Bugünün henüz tamamlanmaması seriyi bozmaz; önceki planlı eksik gün bozar. En uzun seri geçmişteki rekoru korur; 400 günlük yapay sınır yoktur. |
| H10 | E-posta ve şifreyle hesap oluşturmak ve giriş yapmak istiyorum. | Firebase Authentication kullanılır. Kayıtta isim ve en az sekiz karakterlik şifre ile şifre tekrarı gerekir. Hatalar kullanıcıya açıklanır; şifre uygulama veritabanına yazılmaz. |
| H11 | Google hesabımla giriş yapmak istiyorum. | Resmi Google Sign-In ile kimlik doğrulanır; Firebase oturumu açılır. İptal ve yapılandırma hataları açıklanır. |
| H12 | Şifremi unuttuğumda sıfırlamak istiyorum. | Firebase üzerinden e-posta talep edilir. Yanıt hesap varlığını açıkça ifşa etmez. |
| H13 | Verilerimi farklı cihazlarda görmek istiyorum. | Hesap verileri Firestore'da users/{uid}/habits altında saklanır. Anlık güncellemeler izlenir. Çevrimdışı yazılar SDK önbelleğinde bekletilir; bekleyen ve önbellekten gelen veri durumu gösterilir. |
| H14 | Yalnız kendi verilerime erişilmesini istiyorum. | Okuma, sorgu, oluşturma, düzenleme ve silme için Firebase UID yol sahibiyle eşleşmelidir. Oturumsuz ve farklı UID erişimleri reddedilir. Hesap değişiminde önceki ekran yığını ve dinleyiciler kapatılır; bildirimler yeniden oluşturulur. |
| H15 | Profilimde hesabımı ve senkron durumunu görmek istiyorum. | İsim, e-posta, e-posta doğrulama durumu ve senkron durumu görünür. Çıkış onaylıdır; bekleyen yazılar varken çıkış engellenir. |
| H16 | Açık, koyu veya sistem temasını seçmek istiyorum. | Tema tüm ekranlara uygulanır ve uygulama yeniden açıldığında korunur. |
| H17 | Hesap açmadan cihazımda kullanmak istiyorum. | Yerel SQLite modu kullanılabilir. Yerel kayıtlar hesaba kendiliğinden yüklenmez; hesap verilerinden ayrıdır ve yerel moda dönünce görünür. |
| H18 | Sorun olduğunda ne yapabileceğimi görmek istiyorum. | Yükleme/senkron ve bildirim hataları yeniden deneme sunar. Form ve mutasyon hataları mesaj gösterir. Uygulama öne gelince ve gün değişince tarih/bildirimler yenilenir. |

## Veri ve tutarlılık kararları

- SQLite sürüm 1 → 2 geçişi alışkanlıkları ve tüm tamamlanmaları korur. Sayısal eski kimlikler `legacy-N` biçimine çevrilir. Yeni kimlikler güvenli rastgele 128 bittir.
- Eski sürüm oluşturulma tarihi tutmuyordu. İlk tamamlanma tarihi, yoksa geçiş günü başlangıç kabul edilir; gerçek eski oluşturulma tarihi kurtarılamaz.
- Her alışkanlık etkili tarih → gün maskesi geçmişi tutar. Aynı gün yapılan son plan değişikliği o gün için geçerlidir.
- Bulut metadata değişikliklerinde son sunucu yazısı kazanır. Tamamlanmalar ayrı tarih alanlarına yazılır; farklı günlerdeki eşzamanlı tamamlamalar birbirini ezmez. Aynı günün değişikliklerinde son yazı kazanır.
- Yerel ve hesap verileri ayrı çalışma alanlarıdır. Otomatik taşıma veya birleştirme bu sürümde yoktur.
- Yerel bildirimler cihaz saat diliminde haftalık tekrarlanır. Android pil optimizasyonu nedeniyle tam dakika garantisi verilmez. Cihaz saat dilimi değişikliği uygulama öne geldiğinde yeniden hesaplanır.
- Bildirim yeniden başlatma alıcıları tanımlıdır. Hesaptan çıkış veya oturum değişimi sırasında eski kullanıcıya ait bildirimler kaldırılır. Kilit ekranındaki içerik özel görünürlük kullanır.
- Firestore belge boyutu sınırı nedeniyle günlük tarih haritası en fazla 10.000 tamamlanma içerir. Bu küçük proje için yeterlidir; daha uzun kayıtlar için tarih belgelerine geçiş gerekir.

## Doğrulama

`flutter analyze`, `flutter test`, `flutter build apk --debug`.

Streak testleri: plansız günler, eksik bugün, kaçırılmış gün, rekor, 500 günlük seri, artık yıl, yıl geçişi, gelecek tarihler, oluşturulma tarihi ve plan düzenlemesi. Veritabanı testleri: eski şemadan geçiş, tamamlama geçmişi, düzenleme, yeniden açma ve silme zinciri.

Gerçek Firebase giriş/senkron testleri proje bağlandıktan sonra; gerçek Android bildirim teslimi izin, arka plan, yeniden başlatma ve pil ayarlarıyla cihaz üzerinde doğrulanmalıdır. Ayrıntılar `firebase-setup.md` içindedir.

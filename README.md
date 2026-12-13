# Trackr — SE380

Android için Flutter alışkanlık takip uygulaması. Yerel SQLite kullanımı, alışkanlık düzenleme, hatırlatmalar, haftalık istatistikler, profil ve koyu mod içerir. Firebase bağlandığında e-posta/Google girişi ve kullanıcıya özel Firestore senkronizasyonu açılır.

- Gereksinimler ve kullanıcı hikayeleri: [docs/requirements.md](docs/requirements.md)
- Firebase bağlantısı ve cihaz kabul testleri: [docs/firebase-setup.md](docs/firebase-setup.md)
- Geliştirme: Flutter 3.38.7 / Dart 3.10+, Android SDK ve Java 17.
- Kontrol: `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug`.

Firebase yapılandırması olmadan **Continue on this device** ile kullanılabilir. Kayıtlar otomatik olarak bir hesaba yüklenmez.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

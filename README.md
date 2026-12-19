# IronLog

**Antrenman Kayıt ve İlerleme Takip Uygulaması**

IronLog, spor salonunda yapılan her seti hızlıca kaydetmeyi, geçmiş antrenmanları listelemeyi ve her hareket için tahmini 1RM (tek tekrar maksimumu) gelişimini grafikle göstermeyi amaçlayan bir Flutter uygulamasıdır. Hesap gerektirmez, internet olmadan çalışır ve tüm veriler cihazda tutulur.

Mobil Uygulama Programlama dersi final projesi.
Ata Yılmaz · 2203022046 · Bilgisayar Mühendisliği · İstanbul Beykent Üniversitesi

## İndir (Android APK)

Android telefona kurulabilen APK dosyası: **[IronLog.apk – son sürüm](https://github.com/atayilmaz-dev/IronLog/releases/latest)**

APK, her güncellemede GitHub Actions tarafından otomatik olarak derlenir. Telefonda dosyayı açınca “bilinmeyen kaynaklardan yükleme” izni istenirse onaylamak yeterlidir.

## Ekran görüntüleri

| Programs | Workout | Exercises | History | Progress |
|---|---|---|---|---|
| ![Programs](docs/screenshots/programs.png) | ![Workout](docs/screenshots/workout.png) | ![Exercises](docs/screenshots/exercises.png) | ![History](docs/screenshots/history.png) | ![Progress](docs/screenshots/progress.png) |

## Özellikler

- **Hazır programlar:** Göğüs, sırt, bacak, omuz, kol ve karın için 6 program; set ve tekrar hedefleri hazır.
- **Hızlı set kaydı:** Tekrar ve kilo girilir, her set anında kaydedilir; tahmini 1RM hemen gösterilir.
- **Egzersiz kütüphanesi:** [wger](https://wger.de) API’sinden alınan, çizimli 288 egzersiz; isimle arama.
- **Antrenman geçmişi:** Tarih, süre, set sayısı ve toplam hacim (tekrar × kilo).
- **İlerleme grafiği:** Seçilen hareket için tahmini 1RM çizgi grafiği (Epley formülü).
- **Çevrimdışı çalışma:** Katalog bir kez indirildikten sonra internet gerekmez; uygulama kapanırsa yarım kalan antrenman kurtarılır.

## Kullanılan teknolojiler

| Alan | Paket |
|---|---|
| Arayüz | Flutter 3.50, `material_ui` (Material 3) |
| Durum yönetimi | `flutter_riverpod` 3 |
| Veritabanı | `drift` + SQLite (`drift_flutter`) |
| Ağ | `dio` |
| Görseller | `cached_network_image` |
| Grafik | `fl_chart` |
| Biçimleme | `intl` |

## Mimari

```
lib/
├── core/            Ortak tipler: Result/Failure, doğrulayıcılar, sabitler
├── domain/          İş kuralları: 1RM hesabı, hazır programlar
├── data/
│   ├── local/       Drift veritabanı, tablolar ve DAO'lar
│   ├── remote/      wger API istemcisi (dio) ve DTO'lar
│   └── repositories/ ExerciseRepository, WorkoutRepository
└── presentation/
    ├── providers/   Riverpod provider'ları
    ├── screens/     Workout, Programs, Exercises, History, Progress
    └── widgets/     Ortak widget'lar (set ekleme penceresi vb.)
```

- **Tek doğruluk kaynağı yerel veritabanıdır.** Ekranlar sadece veritabanını izler; API yalnızca egzersiz kataloğunu veritabanına yazar.
- **Repository’ler exception fırlatmaz,** `Result<T>` döndürür; her hata (`NetworkFailure`, `ServerFailure`, `DatabaseFailure`…) kullanıcıya anlaşılır bir mesaj olarak gösterilir.
- **Veritabanı:** `Exercises`, `WorkoutSessions`, `WorkoutSets` tabloları; şema v1 → v2 migration ile `imageUrl` sütunu eklendi.

## Çalıştırma

Gereksinimler: Flutter 3.50 (Dart 3.14); iOS için Xcode, Android için Android SDK. Proje iOS Simulator üzerinde geliştirildi; Android APK’sı GitHub Actions ile derlenir.

```bash
flutter pub get
flutter run
```

Drift’in ürettiği `*.g.dart` dosyaları depoya dahildir; tablolarda değişiklik yapılırsa yeniden üretmek için:

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

Uygulama ilk açılışta egzersiz kataloğunu internetten indirir. Örnek veri görmek için History veya Progress ekranı boşken görünen **Load demo data** düğmesi 4 haftalık örnek antrenman oluşturur.

## Testler

```bash
flutter test
```

41 otomatik test bulunur: API cevaplarının parse edilmesi, sahte sunucuyla hata senaryoları (500, bozuk JSON, sayfa sınırı), veritabanı (cascade silme, foreign key, migration), giriş doğrulama, 1RM hesabı ve internetsiz ilk açılış.

## Veri kaynağı

Egzersiz verileri ve çizimleri açık kaynaklı [wger Workout Manager](https://wger.de) API’sinden alınır (API anahtarı gerektirmez).

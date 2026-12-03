# Hanio App

Hanio ERP/CRM'in Flutter istemcisi (Android + web). Saha satış ekibi ve şirket sahibi için
müşteri/partner, teklif ve sipariş (uzaktan ya da ıslak imzayla onay), stok ve depo, tahsilat/ödeme,
iade/değişim, ziyaret, görev ve bildirim ekranlarını içerir.

- Backend ayrı repoda: [`hanio-api`](https://github.com/murattarslan-dev/hanio-api)
  (Go/Fiber, prod: `https://api.hanio.app/api/v1`).
- Web: `master`'a her birleşmede Cloudflare Pages'e yayınlanır.
- Android: `v*` tag'i Google Play "internal testing" kanalına gider.

## Gereksinimler

| Araç | Sürüm | Not |
| --- | --- | --- |
| Flutter | 3.50.1 (Dart 3.14) | `.tool-versions` ile aynı |
| JDK | 21 (temurin) | Yalnız Android derlemesi için; derleme hedefi Java 17 |
| Android SDK | — | Yalnız APK/AAB üretirken; CI'da üretilir, yerelde şart değil |

Sürüm değiştirirken `.tool-versions`, `CLAUDE.md` ve `.github/workflows/*.yml` birlikte güncellenir.

## Kurulum

```bash
flutter pub get          # bağımlılıklar + l10n kodu (gen-l10n) üretilir
```

Yerelde API'yi çalıştırmak için `hanio-api` reposundaki `make dev` (Postgres + Mailpit container'da,
API `localhost:8080`'de).

## Çalıştırma

```bash
# Web (port sabit olmalı: API CORS listesinde 3000 var; 8080'i yerel API kullanır)
flutter run -d chrome --web-port 3000

# Android emülatör
flutter run -d emulator-5554

# Canlı API'ye karşı
flutter run -d chrome --web-port 3000 --dart-define=API_BASE_URL=https://api.hanio.app/api/v1
```

### API adresi (`API_BASE_URL`)

`lib/core/config/env.dart` adresi şu sırayla seçer:

1. `--dart-define=API_BASE_URL=...` verilmişse her zaman o.
2. Debug'da web → `http://localhost:8080/api/v1`, Android emülatör → `http://10.0.2.2:8080/api/v1`.
3. Release'de canlı API.

Push bildirimleri (FCM) için ayar `lib/core/push/firebase_config.dart` ve
`web/firebase-messaging-sw.js`'tedir (gizli değil, commit'lenir; ikisi aynı kalmalı).

## Komutlar

```bash
flutter analyze                          # uyarısız olmalı (info dahil)
dart format --set-exit-if-changed lib test
flutter test                             # tüm testler (UX kuralları, düzen matrisi, golden'lar)
flutter test --update-goldens test/layout   # ortak bileşen değişince golden'ları yenile
dart run tool/l10n_merge.dart && flutter gen-l10n   # yeni metin eklenince
flutter build web --release --dart-define=API_BASE_URL=https://api.hanio.app/api/v1
```

Kullanıcıya görünen metinler Türkçedir ve koda gömülmez: `lib/l10n/parts/<modul>.arb` →
`lib/l10n/app_tr.arb`. Terimler için `docs/terimler.md`.

## Mimari

Ayrıntılı kurallar **[ARCHITECTURE.md](ARCHITECTURE.md)**'de; yeni ekran, rota, modül, tema ya da
navigasyon işinden önce okunmalı. Kısaca:

- Her `lib/features/<modul>/` tek dış yüzey verir: `<modul>_module.dart` (`XRoutes`, `xRoutes()`,
  `XNav`). `app_router.dart` yalnız toplayıcıdır.
- Renk ve gölge yalnız `context.palette`'ten (`AppPalette`) gelir.
- Sabit kabuk (`app_shell.dart`): sayfalar `Scaffold(body: ...)` döndürür, AppBar yok.
- Durum yönetimi Bloc/Cubit; repository'ler `sl` (get_it) üzerinden bağımlılık alır. Testlerde
  sayfalara isteğe bağlı `repository:` parametresiyle sahte depo verilir.
- Material, Flutter 3.47+ ile ayrı pakette: `package:material_ui/material_ui.dart`.

Kod, UX ve güvenlik kuralları `CLAUDE.md`'de.

## Testler

- Saf iş kuralları `lib/features/<modul>/logic/` altında, testleri `test/features/<modul>/`.
- Ekran testleri `test/support/l10n_app.dart`'taki `testApp` / `testLocalizationsDelegates`
  ile kurulur; sahte depolar ilgili test klasöründedir (ör. `test/features/orders/mock_order_repository.dart`).
- `test/core/ux_rules_test.dart` ve `test/core/no_lira_symbol_test.dart` kod kurallarını denetler.
- `test/layout`: 320/360/1280 px × açık/koyu × 1.0/1.3 yazı ölçeği düzen matrisi ve golden'lar.
  Yeni ekran buraya eklenir.

## Bileşen kataloğu (Widgetbook)

`widgetbook/` ayrı bir Flutter uygulamasıdır: `lib/core/widgets` bileşenlerini açık/koyu tema,
telefon/tablet/masaüstü genişlikleri ve yazı ölçeğiyle gösterir.

```bash
cd widgetbook && flutter pub get && flutter run -d chrome --web-port 3001
```

`lib/core/widgets` altına eklenen her yeni paylaşılan bileşen katalogda bir use case alır.
Ayrıntılar: `widgetbook/README.md`.

## CI ve sürüm

| İş akışı | Tetik | Ne yapar |
| --- | --- | --- |
| `ci.yml` | Her PR ve `master` | Format, analiz, tüm testler; `widgetbook/` analiz + test |
| `deploy-web.yml` | `master`'a push | `flutter build web` → Cloudflare Pages |
| `release-android.yml` | `v*` tag'i | İmzalı AAB → Google Play internal |

- `master`'a doğrudan push edilmez; PR açılır (birleşme web'i yayınlar).
- Commit mesajları Conventional Commits, Türkçe, ASCII (`feat(orders): ...`).
- Sürüm `pubspec.yaml` `version:` alanında, ayrı `chore: surum x.y.z` commit'iyle artırılır;
  build numarasını CI üretir.
- Android imzası (keystore, `key.properties`) yalnız CI secret'larından üretilir; `android/key.properties`
  ve `*.jks` asla commit'lenmez.

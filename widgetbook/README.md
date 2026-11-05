# Hanio Widgetbook

Hanio'nun paylaşılan bileşenleri (`lib/core/widgets`) için bileşen kataloğu. Ana
uygulamadan ayrı bir Flutter uygulamasıdır: kendi `pubspec.yaml`'ı vardır,
bileşenleri `hanio_app: {path: ../}` bağımlılığıyla kullanır. Ana uygulamanın
`pubspec.yaml`'ına ya da `lib/`'ine dokunmaz.

- Paket: `widgetbook` 3.21.x (Flutter 3.35.5 ile uyumlu son sürüm; 3.22+ Flutter 3.38 ister).
- Kod üreteci (`widgetbook_generator` / `build_runner`) **yok**: katalog ağacı elle yazılır.

## Çalıştırma

```bash
cd widgetbook && flutter pub get && flutter run -d chrome --web-port 3001
```

`3000` ana uygulamanın, `8080` yerel API'nin portudur; katalog `3001`'de açılır.
Katalog API'ye bağlanmaz, örnek veri kullanır.

Kontroller:

```bash
cd widgetbook
flutter analyze                 # uyarısız olmalı
flutter test                    # her use case hatasız kurulmalı
flutter build web --release     # statik site: build/web
```

## Eklentiler (addon)

| Eklenti | Seçenekler |
| --- | --- |
| Viewport | Telefon (360), Küçük telefon (320), Telefon (390), Tablet (800), Masaüstü (1280), None |
| Locale | `tr-TR` (Material yerelleştirmeleri) |
| Theme | Açık / Koyu (`AppTheme.light()` / `AppTheme.dark()`) |
| Text scale | 1,0 – 2,0 (0,1 adım; 1,0 / 1,3 / 2,0 kontrol edilir) |
| Zemin | Uygulamanın zemini: `palette.background` + saman kağıdı dokusu (`hanio_app` paketinin asset'i) |

"Zemin" eklentisi use case'i kendi `Navigator`'una da koyar: `showDialog`,
`Navigator.push` ve `UnsavedChangesGuard` seçili viewport, tema ve yazı ölçeği
içinde çalışır. `useRootNavigator: true` kullanan alt paneller (partner seçici,
imza paneli) Widgetbook'un kök navigator'ında, yani viewport'un dışında açılır.

## Klasör yapısı

```
widgetbook/
  lib/main.dart                     # Widgetbook + addon'lar + catalogDirectories()
  lib/support/catalog_frame.dart    # zemin + iç Navigator
  lib/support/sample.dart           # CatalogPage, örnek partner/kategori/tarih
  lib/use_cases/hanio_ui_use_cases.dart   # hanio_ui.dart bileşenleri
  lib/use_cases/dialog_use_cases.dart     # confirmAction, runWithExpiredConfirm
  lib/use_cases/form_use_cases.dart       # UnsavedChangesGuard
  lib/use_cases/input_use_cases.dart      # KDV modu, kategori, partner, imza, barkod
  test/use_cases_smoke_test.dart    # tüm use case'ler hatasız kurulur
```

## Yeni use case ekleme

1. Bileşenin grubuna uyan `lib/use_cases/*.dart` dosyasındaki listeye bir
   `WidgetbookComponent` (bileşen adı, kod adıyla aynı) ya da var olan bileşene
   yeni bir `WidgetbookUseCase` ekle. Use case adları Türkçe:

   ```dart
   WidgetbookComponent(name: 'HanioChip', useCases: [
     WidgetbookUseCase(
       name: 'Tonlar',
       builder: (context) => CatalogPage(children: [
         HanioChip(
           context.knobs.string(label: 'Metin', initialValue: 'Onaylandı'),
           tone: HanioTone.amber,
         ),
       ]),
     ),
   ]),
   ```

2. Gövdeyi `CatalogPage` ile kur (uygulamadaki gibi `Scaffold(body: ...)`,
   AppBar yok). Ucuzsa knob ekle (`context.knobs.string/boolean/int.slider`,
   `object.dropdown`).
3. Örnek veri gerçekçi ve Türkçe olsun: tutar `money(v, currency: 'TRY')`
   (TL simgesi yok), tarih `dayText(...)`, iletişim bilgisi sahte
   (`.example`, `0500`). Ağ isteği atma; arama/kayıt gerekiyorsa
   `Future.delayed` ile sahte fonksiyon ver.
4. Etkileşim gerekiyorsa küçük bir `StatefulWidget` yaz (örnek:
   `_FilterChipsDemo`, `_PagerDemo`). Kamera gibi donanım isteyenler yalnız
   tetikleyiciyle gösterilir.
5. Yeni bir grup dosyası açtıysan `main.dart` → `catalogDirectories()`'e ekle.
6. `flutter analyze` ve `flutter test` temiz olmalı. Smoke testi yeni use case'i
   kendiliğinden kapsar.

## Kural

`lib/core/widgets` altına eklenen **her yeni paylaşılan bileşen** bu katalogda
en az bir use case alır (aynı iş içinde). Var olan bileşenin yeni bir durumu
(ton, yükleniyor, hata) eklendiğinde ilgili use case da güncellenir.

Katalogda olmayanlar ve nedeni: `PrivateImage` (oturum + `POST /files/link`
ister), `LocationPickerField` (OpenStreetMap karoları ve konum izni), `ImportExportMenu`
(`sl<DioClient>` ile API'ye dosya yükler/indirir), `HanioLogo` / `BrandMarkRow`
(marka varlığı, etkileşim yok).

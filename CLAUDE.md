# Hanio App (hanio_app) — Claude talimatları

Hanio ERP/CRM'in Flutter istemcisi (Android + web). Backend ayrı repoda:
`hanio-api` (Go/Fiber, `https://api.hanio.app/api/v1`).

## SDK sürümleri

Sürüm değiştirirken `.tool-versions` ve `release-android.yml` ile birlikte
güncelle.

```sdks
flutter 3.50.1
jdk 21
```

- Dart SDK: Flutter 3.50.1 ile Dart 3.14 gelir. `pubspec.yaml` alt sınırı (`>=3.3.0`) dil sürümüdür;
  yükseltilirse yeni lint'ler (`use_null_aware_elements`, `unnecessary_underscores`) açılır, `dart fix --apply` ile ayrı iş.
- **Material ayrı pakette (Flutter 3.47+):** `package:flutter/material.dart` kullanımdan kalktı; import her yerde
  `package:material_ui/material_ui.dart` (`GlobalMaterialLocalizations` da oradan, `flutter_localizations`'tan değil).
  Yeni kodda eski import'u kullanma. Eski Material kullanan bağımlılıklar (printing `PdfPreview`, fl_chart, flutter_map,
  mobile_scanner, go_router) temayı `main.dart` builder'ındaki `MaterialUiCompatibilityBridge`'den alır; hepsi geçince
  köprüyü kaldır. Eski `ThemeData`/`TextTheme` tipi bekleyen bir paket (ör. widgetbook) material_ui tipiyle uyuşmaz.
- ListTile ailesi (`ListTile`, `SwitchListTile`, `CheckboxListTile`, `ExpansionTile`) zeminli bir kartın içindeyse
  `Material(type: MaterialType.transparency, child: ...)` ile sarılır (3.50 debug uyarısı: dalga/zemin kartın altında kalır).
- Android: AGP 9.3.1, Gradle 9.5.0, Kotlin 2.4.20, hedef Java 17, derleyen JDK 21 (Flutter 3.50 şablonu; `android.builtInKotlin=false`).
  KGP uygulayan eklenti uyarısında (şu an `in_app_review`) eklenti yeni sürüme geçince tekrar bak.
- Android build için JDK 21 (temurin): AGP 9.3 lint'i JDK 21 API'si (`List.removeLast`) kullanır, JDK 17'de
  release derlemesi `lintVitalAnalyzeRelease`'de çöker. Derleme hedefi (`jvmTarget`) yine Java 17. Android SDK yalnızca APK/AAB üretirken gerekir;
  CI'da (release-android) üretilir, yerelde şart değil.

## Komutlar

```bash
flutter pub get
flutter analyze                 # uyarısız olmalı (info dahil)
dart format lib test            # biçim; --set-exit-if-changed ile 0 dönmeli
flutter test                    # tüm testler geçmeli
flutter build web --release --dart-define=API_BASE_URL=https://api.hanio.app/api/v1
```

- API hedefi `lib/core/config/env.dart`: `--dart-define=API_BASE_URL` her zaman
  öncelikli; debug'da web → `localhost:8080`, Android emülatör → `10.0.2.2:8080`.
- Web'i yerelde çalıştırırken `--web-port` sabit olmalı (API CORS listesinde
  `3000` var). `8080`'i seçme, yerel API onu kullanıyor.

## Mimari

Ayrıntılı kurallar `ARCHITECTURE.md`'de (aynı içerik `hanio-architecture`
skill'inde de var). Yeni ekran, rota, modül, tema veya navigasyon işinden önce
mutlaka oku:

@ARCHITECTURE.md

Kısa özet (bunları bozma):
- **Modül yalıtımı:** her `features/<modul>/` tek dış yüzey verir:
  `<modul>_module.dart` (`XRoutes` + `xRoutes()` + `XNav` extension).
  `app_router.dart` yalnızca toplayıcıdır, modül sayfası import etmez.
- **Tek palet:** renk ve gölge yalnızca `context.palette` üzerinden gelir. Hex
  gömme, yeni renk sınıfı açma.
- **Sabit kabuk:** sayfalar `Scaffold(body: ...)` döndürür. `AppBar` ve
  `bottomNavigationBar` yok. Altta hub için boşluk bırak.
- **Navigasyon:** ham string ile `context.go('/home/...')` yasak. Modülün nav
  extension'ını kullan.
- Opak scaffold/zemin verme, kağıt dokusunu kapatır.

## Kod kuralları

- `analysis_options.yaml`: `flutter_lints` + `prefer_const_constructors`,
  `prefer_final_locals`. Yeni kod analiz uyarısı üretmemeli.
- Durum yönetimi Bloc/Cubit. Ekran cubit'i sayfada `BlocProvider` ile kurulur,
  repository argümansız (`XRepository()`) oluşturulur ve bağımlılığını `sl`'den alır.
- Kullanıcıya görünen metinler Türkçe ve **koda gömülmez**: `lib/l10n/parts/<modul>.arb` (anahtar öneki = parça adı,
  ör. `orders.arb` → `ordersSaveButton`; ortak metinler `common.arb`). Ekleyince `dart run tool/l10n_merge.dart`
  (→ `lib/l10n/app_tr.arb`) ve `flutter gen-l10n` (pub get de üretir; üretilen `app_localizations*.dart` git'e girmez).
  Widget'ta `context.l10n.x`, context olmayan kodda (doğrulayıcı, logic etiket tablosu, PDF) `l10nCurrent.x`
  (`lib/l10n/l10n.dart`; MaterialApp.builder günceller, varsayılan Türkçe). Etiket tablosu `const Map` değil getter/fonksiyon.
  Kayda yazılan veri (iade nedeni, varsayılan kategori önerileri) ve API değerleri çevrilmez. Testlerde
  `test/support/l10n_app.dart` (`testApp`, `testLocalizationsDelegates`). Kural `ux_rules_test`'te.
- **TL simgesi (U+20BA) kullanma.** Uygulamanın yazı tipi Figtree bu simgeyi içermez, mobilde
  kutu olarak görünür. Tutarlar her yerde para birimi koduyla yazılır: `1.250,00 TRY`,
  `12,3 B TRY` (`money(v, currency: 'TRY')`, dashboard `moneyShort`). Etiketlerde de
  "Birim maliyet (TRY)". `test/core/no_lira_symbol_test.dart` `lib/` altında simgeyi yakalar.
- Kod yorumları mevcut stile uyar (çoğunlukla Türkçe, ASCII).
- **UX kuralları** (her yeni ekran/eylemde; ortak altyapı `lib/core`):
  - Düzenleme formu veri gelmeden açılmaz: yükleme hatası `HanioError(onRetry:)`, boş form değil. Hata hiçbir yerde
    `catch (_) {}` ile yutulmaz ve "kayıt yok" gibi gösterilmez. Filtre/arama boşsa `HanioNoResults`, gerçek boşsa
    `HanioEmptyState` + CTA. Mobil liste/detayda `RefreshIndicator`; aksiyon sonrası yenileme sessiz (spinner'a dönmez).
  - Gövde `core/utils/form_values.dart` ile kurulur: düzenlemede boş alan `putText`/`putValue` ile gönderilir (yoksa
    kullanıcı alanı temizleyemez). Doğrulama alan altında (`emailText`, `phoneText`, `taxNumberText`, `percentText`,
    `amountText`, `rangeText`), uygun `keyboardType` ve `textInputAction`.
  - Her form `UnsavedChangesGuard(dirty:)` ile sarılır; form çıkışı "Vazgeç" (`UnsavedChangesGuard.leave`). Kabuk geri oku
    `maybePop` kullanır, kabuk gezintileri `allowLeave` sorar. "İptal et" yalnız kaydı iptal etmek demektir.
  - Yıkıcı/geri dönüşsüz eylem `confirmAction` (tehlike rengi, sonucu anlatan metin). İstek atan düğme istek sürerken
    kilitli (`HanioButton(loading:)`). Diyalog içi hata diyalogda gösterilir, SnackBar'a değil.
  - Çipler: Material `ChoiceChip`/`FilterChip` rengi temadan (`chipTheme`): seçili zemin `primary`, onay işareti ve
    metin `onPrimary` (seçili ama pasif çip de), seçili olmayan metin `ink2`; ekranda `labelStyle`/`selectedColor`
    verme (`test/core/chip_theme_test.dart` AA kontrastı denetler). Elle çizilen seçim çipinde (seçili zemin
    `primary`) ikon VE metin `onPrimary` olmalı.
  - Tarih `dayText` / `dateTimeText` (yerel saat; ISO metin kesme yok), tutar `money(v, currency:)`. İkon-yalnız düğmede
    `tooltip`; `GestureDetector` ile düğme yapma (InkWell + Semantics); dokunma hedefi ≥ 44 dp. Metin rengi `ink3`
    kontrastı AA'ya göre ayarlı, yeni metin rengi ekleme. Yazı boyutu `context.type` ölçeğinden (`micro` 11 · `caption` ·
    `label` · `bodySm` · `body` · `button` · `title` · `headline` · `kpi`); yeni kodda `fontSize:` gömme, 11 pt altı yok. Barkodla çok kalem giriliyorsa `showContinuousScanner`.
  - Global arama `core/shell/global_search.dart` (Ctrl+K): müşteri, sipariş, ürün, tahsilat.
  - Terimler `docs/terimler.md` (Vazgeç/İptal et, Tahsilat/Ödeme, İsteğe bağlı ...); kural ihlalleri
    `test/core/ux_rules_test.dart`'ta yakalanır (Material renk sabiti, modülde hex, ISO tarih kesme, ASCII Türkçe,
    yasak terim varyantı).
  - Kullanılabilirlik ölçümü `core/analytics/ux_metrics.dart` (form terk, tekrar dene, onay sonucu, arama): varsayılan
    KAPALI (yalnız debug konsolu). Bir hedefe bağlamadan önce KVKK aydınlatma metni güncellenir; olaylara kişisel veri
    konmaz.
- İş kuralı içeren mantığı (fiyat, KDV, paket, sıralama vb.) saf fonksiyonlara
  ayır ve `test/` altına test yaz. Mevcut örnekler: `bundle_pricing_test.dart`,
  `vat_mode_test.dart`, `test/features/...`.
- Ürün kategorisi serbest metindir ama formda `CategoryField` (`core/widgets/category_field.dart`)
  mevcut kategorilerden (`/products/facets`) otomatik tamamlama verir; eşleme kuralı
  `core/utils/category_suggestions.dart` (Türkçe I/İ duyarsız, önce başlayanlar). Tahsilat formundaki
  gider/gelir kategorisi aynı bileşeni kullanır (`GET /payments/categories` + varsayılan öneriler). API kategoriyi kırpılmış saklar. Yeni kategori yazmak serbesttir.
- Backend ile uyum: **işlem yaşam döngüsü** (sahip kararı 11.12.2026): her işlem `aktif → iptal`; iptal edilmiş kayıt
  **yeniden aktif** edilir ya da **kalıcı olarak silinir** (yalnız owner, `features/activity`). Ana veride (partner, ürün)
  iptal = pasife alma, kalıcı silme yalnız hiçbir işlemde kullanılmayan pasif kayıtta. Paket ve depo pasife alınır.
  Durum yalnızca aksiyonlarla değişir. API'de olmayan bir alan/uç nokta için mock veri ekleme; gerekiyorsa `hanio-api`'de
  de değişiklik yap.
- **İşlem geçmişi** (`features/activity`, `ActivityRoutes.list` = `/home/activity`; hub menüsü, geniş ekran bandı/yan
  menü ve Ayarlar → Bildirimler kartı): API `GET /activity` tüm modüllerin işlemlerini tek listede verir (sipariş/teklif,
  tahsilat/ödeme/gider, iade, stok girişi, sayım, elle hareket, ziyaret, görev, partner, ürün, çek/senet, aktarım). Arama,
  durum çipleri (Tümü/Aktif/İptal edilen) ve filtre paneli (modül çoklu, kullanıcı, partner `PartnerPickerField`, tarih
  aralığı; `logic/activity_filter.dart`, testli). Satıra dokununca kaydın kendi detayı modülün nav extension'ıyla açılır
  (`activityTarget`). Owner satır menüsünden İptal et / Yeniden aktif et / Kalıcı olarak sil: `runLifecycleAction` önce
  `POST /activity/:module/:id/preview` okur; engel varsa gerekçeler diyalogda (ör. "Merkez deposunda 12 adet var, 20
  gerekiyor"), yoksa `confirmAction` zinciri (birlikte etkilenecek kayıtlar), etkileri, notları ve yeniden aktif etmede
  "birlikte iptal edilen kayıtları da yeniden aktif et" seçimini gösterir; silmede "Bu işlem geri alınamaz". Plan/etiket
  ayrıştırma `logic/lifecycle_plan.dart`, `logic/activity_labels.dart` (testli). Owner olmayana eylem gösterilmez (API de
  403). Detay sayfaları iptal edilmiş kayıtta `LifecycleActionsCard` (module export'u) gösterir: sipariş, tahsilat ve
  iade detayı (siparişte owner'a eski "Teklifi sil" düğmesi yerine). Owner kontrolü `sessionIsOwner` (AuthCubit yoksa false). Etki/engel metinlerini API üretir (ASCII Türkçe), app çevirmez.
- Siparişler listesi (`features/orders`): üstte arama kutusu (`q`: müşteri adı / sipariş kodu,
  sunucuda), hızlı durum/ödeme çipleri ve "Filtre" paneli (müşteri `PartnerPickerField` ile
  sunucuda aranır; teslim, tarih, tutar). `OrderRoutes.forCustomer(id)` /
  `context.goOrders(customerId:)` listeyi o müşteriyle filtreli açar (partner detayı "Tümü").
  Liste satırında müşteri adı API'nin `customer_name` alanından gelir. Aramalı partner seçici
  `core/widgets/partner_picker.dart`'tadır.
- **Uygulama içi asistan** (`features/assistant`, `AssistantRoutes.chat` = `/home/assistant`): yalnız `/auth/me` →
  `company.assistant_enabled` açıksa görünür (`User.assistantEnabled`; null = henüz okunmadı, kapalı sayılır). Açıkken mobil
  hub iki düğmedir (hareketli `AssistantIcon` + menü), geniş bantta ikon çıkar; kapalıyken kabuk eskisiyle birebir aynıdır
  (golden `shell_hub_default`). Sohbet genel `AssistantCubit`'te (main.dart) durur, **kaynağı
  sunucudur** (sahip kararı 30.12.2026): `GET /assistant/conversation` açık sohbeti ekrandaki hâliyle verir (uygulama kapanıp
  açılınca, web yenilenince, başka cihazda). Cihazda yalnız bellektedir, `bindUser` ile çıkışta ve kullanıcı/şirket
  değişiminde silinir; sohbeti ya da taslak metni diske YAZMA. Durum + sohbet ilk kez okunana kadar (`ready`) ekranda
  spinner/hata + "Tekrar dene" durur, boş sohbet gösterilmez. Birleştirme `logic/saved_chat.dart` (sunucu geçerlidir;
  yalnız ona hiç ulaşmamış mesaj kalır), süren isteğin sonucu `pollEvery` ile sorulur. Uç yoksa (404, eski API) eskisi gibi.
  - **Süre:** yarım iş yokken 30 dk sessiz kalan sohbet ekrandan ve bağlamdan birlikte gider; karar SUNUCUNUNdur
    (`ended`, yanıttaki `conversation.restarted`), `expires_in` yalnız ne zaman sorulacağını belirler. Yazılmakta olan metin
    (`AssistantCubit.draft`) kalır.
  - **"+":** `unfinishedWork` (`logic/chat_entry.dart`: bekleyen onay, API `awaiting`, yanıtsız/hatalı son mesaj, gönderilmemiş
    metin) doluysa `confirmAction` sorar; sonra `POST /assistant/conversation/close`. Kapatılamazsa sohbet açık kalır.
    Metinde "?" arama yok.
  - **Onay kartı** (`ConfirmCard`): asistan kayıt açmadan önce özet gösterir; "Onayla"/"Vazgeç" `confirmation {id, decision}`
    gönderir, işlemi API saklanan özetten yapar. Düğmeler yalnız `pending` kartın son göründüğü yerde; durum
    `confirmations` ile güncellenir. Kart çizilince yanıt metni yerine `intro` yazılır. Her istek
    `seen_confirmation` taşır (`seenConfirmation`: ekrandaki SON yanıtın bekleyen kartı, yoksa null); yazılı "tamam"ı API yalnız
    ona uygular. Ağ hatasından sonra sohbet sunucudan tazelenir (yanıtı kaybolan mesajın özeti ekrana gelsin).
  - **Bilgilendirme:** `/assistant/status?notice=<kAssistantNoticeVersion>` → `notice {version, accepted, retention_days}`
    kabul edilmemişse karşılama ve mesaj alanı yerine `ChatNotice` durur, "Anladım" `POST /assistant/notice` atar. Kabul
    yalnız sunucudadır; süre metni `retention_days`'ten (`noticePeriod`). Metnin anlamı değişirse API `noticeVersion` ile
    `kAssistantNoticeVersion` birlikte artırılır (eski uygulamaya bilgilendirme dönmez, sohbeti saklanmaz).
  - **Yanıtı bildir** (`widgets/report_dialog.dart`; Google Play yapay zeka içeriği politikası gereği, kaldırma): her
    tamamlanmış yanıtın altında `ReportButton` → neden + isteğe bağlı not → `POST /assistant/reports`. Bilgilendirme kabulünden
    bağımsızdır; pencere neyin gönderildiğini söyler. Aynı yanıt yeniden bildirilince güncellenir (`AssistantState.reports`,
    yalnız bellekte). Uç yoksa (404, eski API) pencerede "şu an bildirilemiyor". Asistanın veri akışı değişirse
    `web/gizlilik` ve Play veri güvenliği formu da güncellenir.

  `conversation_id` sohbet başına bir uuid'dir. Mesaj başına bir `request_id`; "Tekrar dene" ve 401 yenilemesi AYNI
  gövdeyi gönderir, `request_interrupted` tekrar denenmez (`logic/assistant_failure.dart`). Kartları API üretir, bilinmeyen
  tür yok sayılır (`data/assistant_cards.dart`). Kart kaydı `push...Detail` ile sohbetin üstüne açar; "Geri al" mevcut iptal
  uçlarıdır. Dikte (`data/speech_input.dart`) ve ses (`data/audio_output.dart`) arayüz arkasındadır, testte sahtesi
  verilir; dikte metni kendiliğinden gönderilmez, mikrofon izni yalnız düğmeye dokununca istenir. İkon kareleri
  `logic/icon_motion.dart`'taki takvimle istenir (boşta göz kırpmalar arasında kare yok); `AnimationController.repeat`
  kullanma (testlerde `pumpAndSettle` takılır).
- **Teklif temizliği** (API `order/quote_cleanup.go`): satış siparişi detayında müşterinin diğer açık (taslak)
  teklifleri varsa (teklif taslaksa hepsi; onaylı/teslimde yalnız imza anından — detaydaki `signed_at` — önce
  açılmışlar, `signed_at` yoksa öneri yok; `offersQuoteCleanup`/`otherOpenQuotes`) "Diğer açık teklifleri iptal et" kartı çıkar; seçimli onay `showQuoteSelectDialog`
  (`widgets/quote_select_dialog.dart`, hepsi seçili başlar) → `POST /orders/cancel-batch` (hak iadesi ve imza
  talebi kapatma API'de). İptal edilmiş teklif detayda "Teklifi sil" (`DELETE /orders/:id`; owner'da yerine işlem
  geçmişi kartı), listede "İptal" çipi seçiliyken "İptal edilenleri sil" (`POST /orders/delete-batch`). Düğme kuralları `logic/quote_cleanup.dart`
  (testli); imzalı/teslimatlı/iadeli teklif ve yetki (owner ya da oluşturan) API'de denetlenir.
- **Opsiyonlu teklif** (API `order/options.go`): satış teklifinde 2-4 opsiyon; her birinin kendi para birimi, kalemleri,
  paketleri ve ödeme planı var, adı kullanıcıda (boşsa A-D), en fazla biri "Önerilen". Formda "Opsiyon ekle" (kopya ya da
  boş) sekmeleri açar; formun para birimi/kalem/plan alanları her zaman AKTİF opsiyondur, sekme değişince `_OptionDraft`'a
  yazılır (`_stash`/`_restore`). Kayıtta her opsiyon sırayla açılıp doğrulanır, gövdede `options[]` gider (opsiyonsuzsa düz
  gövde). Siparişin gerçek satırları ve tutarı taslakta en düşük opsiyon, gönderimde gönderilen, onayda seçilendir; detayda
  opsiyon kartları, onaylıda seçilen bandı + salt okunur "Seçilmeyen opsiyonlar". Onay panelinde sunulacak opsiyonlar
  işaretlenir (`option_ids`, varsayılan hepsi); birden fazlaysa müşteri imza sayfasında birini seçer (`SignDocument`
  belgedeki `options[]`'tan seçilen/imzalanan opsiyonun siparişini ve sözleşmesini verir, imzada `option_id`). Islak imza
  (PDF) tek opsiyonla gider. Opsiyonlu taslağın PDF/paylaşımı önce opsiyon sorar (`_documentView`). Kurallar ve ayrıştırma
  `logic/quote_options.dart` (testli; `optionAsOrder` opsiyonu sipariş biçimine çevirir). Listede taslakta "n opsiyon"
  (`option_count`).
- **Özel toplam / genel iskonto** (API `order/custom_total_logic.go`; app `orders/logic/custom_total.dart`, aynı kural ve
  aynı test vektörleri, testli): sipariş formunun toplam kartında "Özel toplam" + `VatModeToggle` (KDV dahil/hariç, opsiyon
  başına; `_OptionDraft.customText/customIncl`). Fark tek genel iskontodur, kalemlere matrah oranında dağılır; birim
  fiyat/satır iskontosu değişmez. Hesaplanandan büyükse alan altında hata, kayıt yok. Genel iskonto sonrası net birim
  fiyatı kart maliyetinin altına düşen kalem "Maliyetin altında" uyarısı alır (`breakEvenUnitPrice`, kayıt engellenmez).
  Gövdede `custom_total` (yoksa `null`; anahtar HER ZAMAN gider, opsiyonluda üst düzeyde `null` + `options[].custom_total`)
  ve `custom_total_includes_vat`. API'de `line_total` genel iskonto düşülmüş nettir: ekranlar/PDF/imza sayfası satır
  tutarını `lineAmount` (= `line_total + general_discount`), toplamları `orderSubtotals` ile gösterir ("Ara toplam",
  "Genel iskonto", "KDV matrahı"; `documents_module.dart`). Formda yüklenen satırın iskonto %'si de `lineAmount`'tan.
- **Alış siparişi formu** ("Fatura toplamını gir, gerisi otomatik"; `logic/purchase_lines.dart`, testli): alışta teklif
  yok. Kalem = ürün + miktar + birim fiyat (KDV hariç; varsayılan kartın ALIŞ maliyeti `cost`/`cost_currency`, form para
  birimine çevrilir; `purchaseUnitCost`) + KDV % (üründen, değiştirilebilir; indirilecek KDV/otomatik KDV için şart).
  Satış fiyatı (`price`), kampanya, kademe, satır iskontosu, paket, opsiyon, sözleşme ve KDV dahil/hariç seçimi alışta
  YOK (ürün seçicide de maliyet gösterilir). Kayıtlı alış düzenlenirken kalemin kayıttaki `unit_price`/`tax_rate`'i
  aynen gelir (`purchaseLinesFromOrder`; paket bileşenleri tekli kaleme açılır, tutar aynı); eski satır iskontosu salt
  okunur gösterilir ve aynen gider. Para birimi değişince yazılı fiyatlar/fatura toplamı çevrilir (`convertAmount`).
  Toplam kartında isteğe bağlı "Fatura genel toplamı (KDV dahil)" (`custom_total`, hep `includes_vat: true`):
  hesaplanandan küçükse genel iskonto, BÜYÜKSE fatura farkı (negatif genel iskonto; API `allowSurcharge`, yalnız alış);
  fiyatsız kaleme fark dağıtılamaz (`CustomTotalIssue.noBase`). Negatif `discount_total` her yerde (form, detay, PDF,
  API özeti) "Fatura farkı" (+) olarak gösterilir (`generalDiffKind`, documents_module). Kayıtlı siparişin yönü
  formda değişmez. Ödeme planı alışta da var.
- **Ödeme planı düzenleme** (`logic/payment_plan.dart`): taksit tutar/tarihleri formda elle değişir, elle tutar varken
  "Plan toplamı · Kalan fark" canlı görünür; toplam tutmazsa kayıt yok (API de `400 installments_total_mismatch`).
  Planı yeniden üreten her eylem (tek/vadeli, taksit sayısı, ilk vade, Sıfırla, Eşitle) elle değişiklik varsa
  `confirmAction` ile sorar. Tahsilata bağlı taksit koruması API'dedir (`400 installment_allocated`).
- İade/değişim `features/returns` (`/home/m/returns`; `new`, `exchange`, `scan`, `:id`). Kayıt
  API'de (`POST /returns`) stok, cari, sipariş borcu, kasa ve ciroyu birlikte işler; app hesapları
  yalnız önizleme içindir (`logic/return_math.dart`, API `returns_logic.go` ile aynı kurallar).
  İade önce siparişin açık borcundan düşer, nakit iade kalanla sınırlıdır. Alış iadesi
  (`direction=purchase`) aynı formdan; yönler ters (stok çıkar, tedarikçi öder). Kayıtlar düzenlenmez,
  detaydan iptal edilir (API ters kayıt yazar); yeniden aktif etme/kalıcı silme işlem geçmişinden (owner). Aktif iadesi olan sipariş iptal edilemez
  (`orderHasReturns`). Partner seçimi sunucuda aranır (`PartnerPickerField`). Hızlı menüde
  "İade oluştur", "Değişim gir", "Barkod tara".
- Tahsilat (`features/payments`): kod (THS-/ODM-), iptal (ters kayıt; owner ya da kaydı giren), dağıtım ve
  "açıkta kalan" (avans) hesapları API'dedir; app göstermez/hesaplamaz, yalnız `unallocated_amount`,
  `can_cancel`, `can_allocate` alanlarını kullanır. Form `Idempotency-Key` gönderir (`newIdempotencyKey`,
  form başına bir kez), cari seçimi `PartnerPickerField`, `PaymentRoutes.createFor(customerId:, orderId:,
  direction:)` / `context.pushNewPayment(...)` formu dolu açar (sipariş ve partner detayı "Tahsilat al").
  Dağıtım tutarı taksitin para birimindedir; "Tutarı dağıt", "Dağıtılan" ve fazlalık denetimi `logic/allocation_math.dart`
  ile çevirir (testli; API `payment_logic.go` ile aynı kural ve 0,01 tolerans). Kurlar: tahsilatta formdaki kur, taksitte
  API'nin `fx_rate_to_try`'ı (siparişin dondurulmuş kuru), ciroda senedin alındığı tahsilatın kuru. Kur bilinmiyorsa
  tahminle çevrilmez, dağıtım API'ye bırakılır. Liste filtreleri `logic/payment_filter.dart`, etiket/makbuz metni
  `logic/payment_rules.dart` (testli). Çek/senet aksiyonları (tahsile ver, tahsil, karşılıksız, iade) ve
  geçmişi `check_detail_page.dart` (`logic/check_lifecycle.dart`). Tahsilat takibi `/home/m/payments/collections`
  (`CollectionsPage`, `GET /collections`; söz/not `logic/collection_rules.dart`). Temsilci kasası
  `owner_user_id`; kendi kasası olan kullanıcı "Kasaya teslim et" ile aktarım yapar.
  Kart taksit komisyonu: POS (`credit_card`) hesabı detayında taksit tablosu (`PosRatesCard`,
  `GET/PUT /cash-accounts/:id/pos-rates`); formda "Kart" seçilince POS hesabı seçilir, taksit cipleri ve
  komisyon/net/hesaba geçiş önizlemesi (`logic/card_terms.dart`, API `card_logic.go` ile aynı kural, testli)
  çıkar, gövdeye `card_installments` gider. Vade farkı (%) ve vade (gün) alanları tablodan dolu (ipucu) gelir, o
  tahsilat için değiştirilebilir (`card_commission_rate`, `card_maturity_days`; taksit değişince sıfırlanır;
  `cardPreview(rateOverride:, daysOverride:)`). Vade takvimi satırı komisyon/net'i gösterir ve aktarımı o oranla açar.
- **Tedarikçiye bağlı hesap** (API `wallet/supplier_account.go`): banka ya da POS hesabına tedarikçi bağlanır (yeni hesap
  diyaloğunda isteğe bağlı seçim, hesap detayında "Tedarikçi bağlantısı" bölümü; `supplier_id`, `""` = kaldır).
  Müşteri bu hesaba ödeyince API aynı işlemde tedarikçiye ODM yazar (alış taksitleri FIFO, artan avans, bakiye 0);
  app hesaplamaz. Formda bağlı hesap yalnız cariden EFT/nakit/kart tahsilatında seçilir ve bilgi kutusu çıkar. Bağlı
  POS'ta vade farkını biz öderiz: taksit tablosu + elle oran/vade kendi POS'umuzdaki gibi, önizleme "fark bizden,
  tedarikçi borcumuzdan net düşer" der; ödeme detayında "Vade farkı" satırı (hesap detayında vade takvimi gizli); diğer
  seçicilerden (ödeme, aktarım, çek/senet, KDV onayı, iade) çıkarılır. Kurallar `logic/supplier_account.dart`
  (testli). Detayda karşı kayıt `linked_code` / `linked_partner_name` ("Bağlı kaydı aç"); iptal ikisini birlikte
  geri alır, iptal penceresi bunu söyler.
- Para çıkışı formu (`PaymentFormPage`, "Ödeme türü"): Tedarikçi/cari | Gider (kategori serbest + öneri, KDV hariç
  tutar, KDV oranı, stopaj) | Maaş (personel = kullanıcı, dönem, bordro kalemleri elle; kasadan net çıkar) | Vergi/SGK
  (tür + dönem). Tahsilatta "Diğer gelir" carisiz kategori gönderir. Gövdede `expense` nesnesi; tutar API'de yeniden
  hesaplanır (`wallet/expense_logic.go`), app önizlemesi `logic/expense_math.dart` (testli, aynı kural). Maaş ve
  Vergi/SGK yalnız owner'a görünür (API de denetler). KPI ekranı `PaymentRoutes.insights` (`PaymentInsightsPage`,
  `GET /payments/summary`): nereye harcandı / nereden geldi, gider KDV'si, personel dökümü, vergi/SGK tahakkuk-ödeme
  ("Öde" vergi formunu dolu açar). Kasa detayından hesap bazlı açılır (`insightsFor`). Hızlı menüde "Gider gir".
- Otomatik KDV (API `wallet/vat.go`): onaylı satış ve alışlardan aylık KDV hesaplanır, kapanan ay için
  `status = draft` ödeme açılır (kasaya işlemez). Detayda "Ödemeyi onayla" (`payment_confirm_dialog.dart`,
  `POST /payments/:id/confirm`); taslakta makbuz/iptal yok. KPI ekranında KDV kartı (`GET /payments/vat`; başlangıç
  ayı + devreden `PUT /payments/vat/settings`). Bildirim `tax.vat` → `target_type = payment` → ödeme detayı. App KDV
  hesaplamaz.
- Tahsilat/ödeme faturası: formda ve detayda "Fatura / belge" (`CheckAttachmentsField`; kamera, galeri ya da PDF),
  `uploadInvoice` özel `invoices` klasörüne yükler; formda gövdede `attachments`, detayda
  `POST/DELETE /payments/:id/attachments`. Listede belge sayısı rozeti.
- Tahminler (kayıt değil, hiçbir toplama/bakiyeye girmez, ekranda "Tahmin" rozeti): KPI ekranında çeyreklik tahmini kâr ve
  gelir/kurumlar vergisi (`GET /payments/tax-estimate`, oran `PUT .../settings`; owner) ve yaklaşan düzenli kayıtlar
  (`GET /payments/forecast`, dokununca form dolu açılır: `pushNewPayment(category:, amount:)`). Tahsilat takibinde
  "Beklenen düzenli tahsilatlar", takvimde `CalendarEventType.forecast` (`isMoney = false`, gün toplamına girmez).
  Satırlar `ForecastEntry` (`logic/expense_math.dart`). Tahmin satırına dokununca (KPI, tahsilat takibi, takvim)
  `showForecastSheet` / `context.openForecast(json)`: "Gerçekleşti" formu son kaydın KDV/stopaj oranıyla dolu açar
  (`expenseBaseFromTotal`), "Düzenli değil" kalıbı gizler (`POST /payments/forecast/dismiss`, geri alınabilir).
- Gelir/Gider ekranı: istekler paralel, yan kart hatası kartta "Tekrar dene" ile görünür; ayın ilk 5 günü varsayılan
  dönem "Geçen ay" (`defaultInsightRange`), dönem açıklaması `rangeCaption`. Kayıt yoksa boş durum (kasa yoksa önce
  "Kasa ekle"). KDV satır durumu `vatPeriodStatus` (testli; kapanmış ay + kalan = "Ödenecek", son gün geçtiyse
  "Gecikti"). Kırılım satırı, personel "Maaş geçmişi" ve vergi "Ödemeler" filtreli listeyi açar
  (`PaymentRoutes.listFiltered` / `goPaymentsFiltered`; listede `_ActiveFilterBar`). Kategori birleştirme
  `category_manager.dart` (owner). Bölüm gezintisi için `HanioBody(eager: true)`.
- Ödeme formu: kasa yoksa "Kasa ekle" (`showNewCashAccountDialog`); Vergi/SGK → KDV seçilince o dönemin otomatik
  taslağı varsa elle kayıt yerine "Taslağı aç ve onayla"; maaşta "Son bordroyu kopyala"; kaydedilmeden çıkılırsa
  yüklenen faturalar `DELETE /uploads` ile silinir. Tarihler her yerde `dayText` (`28.10.2026`). Kabuk başlığını
  sayfa `ShellTitle` ile değiştirebilir (ödeme detayı "Ödeme" / "Taslak Ödeme").
- Vadesi geçen ödemeler (partner) API'den gelir, app hesaplamaz: liste `GET /customers?overdue=true`
  ("Borçlu" hızlı filtresi) ve her kayıttaki `overdue_amount` (rozet); çip sayaçları tek istekle
  `GET /customers/stats` (`filterCounts`; eski API'de 4 `limit=1` isteğine düşer); detay
  `GET /customers/:id/overdue` (`data/partner_overdue.dart`, "Vadesi Geçen Ödemeler" kartı).
  "Ödeme iste" (`payment_request_sheet.dart`) satış + ödeme bilgili şablonu
  (`logic/payment_reminder.dart`, testli) siparişteki yetkiliye / diğer bağlantılara WhatsApp
  (wa.me) ya da cihazın e-posta uygulamasıyla (mailto) açar; sunucuya bir şey gitmez.
  wa.me/mailto yardımcıları `core/utils/contact_links.dart`.
- Plan/abonelik yok. Tek kısıt teklif hakkı: satış teklifi oluşturmak 1 hak harcar,
  hak bitince API `402 no_credits` döner (`apiErrorMessage` bunu Türkçe mesaja çevirir).
  Kalan hak `/auth/me` yanıtındaki `credits` alanında, geçmiş `GET /credits/history`'de.
  Satış siparişi iptal edilince API hakkı iade eder (`kind=refund`, +1); işlem geçmişinden yeniden aktif edilen
  teklif hakkı tekrar harcar (`reactivation`, -1; hak yoksa engel), tekrar iptalde `reactivation_refund` (+1).
  Hak geçmişi etiketleri `settings/logic/credit_entry.dart`.
  Elle hak yükleme adımları: `hanio-api/CLAUDE.md` → "Elle teklif hakkı yükleme".
- **Hak paketi satın alma** (`settings/presentation/credits_page.dart`, `SettingsRoutes.credits` = `/home/credits`;
  ayarlardaki "Kalan hak" çipi ve teklif formundaki `402 no_credits` SnackBar'ı "Hak paketi al" buraya `pushCredits` ile
  gelir, form korunur). Paketler API'den (`GET /credits/packages`), fiyat metni Play'den (`in_app_purchase`,
  `data/credit_store.dart` → `PlayCreditStore`). Yalnız Android + owner satın alır; web'de Play Store linki, owner
  olmayana bilgi (`creditBuyMode`, `logic/credit_packages.dart`, testli). `buyConsumable(autoConsume: false,
  applicationUserName: şirket id)`; akıştan gelen satın alma `POST /credits/play/verify` ile doğrulanır, hak API'de
  yazılır ve tüketilir. `completePurchase` yalnız hak yazılınca ya da kalıcı redde (400/409) çağrılır
  (`shouldCompletePurchase`); bekleyen ödeme ve geçici hatada Play satın almayı yeniden teslim eder (sayfa açılışında
  `restorePurchases`), API idempotent olduğu için hak çift yazılmaz. Bildirim `credits.low` → `target_type = credits`.
  `in_app_purchase_android` 0.5.5 Play Billing Library 9.1 kullanır (Play'in Billing 8+ şartı 31.08.2026'dan beri
  geçerli; Billing 9 için son tarih 31.08.2028). Paketi güncellerken Billing sürümüne bak.
- Depo/stok (`features/warehouses`, `features/stock`): depo silinmez, pasife alınır (`setActive`;
  stoğu olan depo pasife alınamaz). Pasif depolar teslimat/iade/transfer seçicilerinde listelenmez.
  Stok girişi çok satırlı **giriş belgesiyle** (`/home/stock-receipts/new`, SGF-0001; GS1 karekod
  okutunca ürün + lot + seri + SKT dolar, `logic/receipt_lines.dart`); belge düzenlenmez, iptal edilir.
  Lot/seri girişi isteğe bağlıdır, girilmeyen miktar lotsuz stoğa yazılır; ürünün `requires_expiry`'si
  varsa girilen partide SKT zorunludur (`shelf_life_days` üretimden SKT hesaplatır). Çıkışta parti
  verilmezse API FEFO uygular; teslimat diyaloğundaki "FEFO" düğmesi aynı öneriyi (`suggestFefo`,
  `logic/stock_lots.dart`) gösterir. SKT'si geçmiş parti API'de `400 expired_lot` döner;
  `core/widgets/expired_lot_confirm.dart` (`runWithExpiredConfirm`) kullanıcıya sorup
  `allow_expired: true` ile tekrar gönderir. Sayım `/home/stock-counts` (SAY-0001; farklar neden ile
  stoğa işlenir), SKT listesi `/home/stock-expiring`, parti paneli `showLotsSheet`. Ortalama maliyet,
  rezerve ve SKT özetleri API'den gelir; app yeniden hesaplamaz. Giriş belgesinin yeniden aktif edilmesi/silinmesi
  işlem geçmişinden (owner). Stok kodu boşsa API `STK-00001`
  sırasıyla verir, tekrar eden kod `sku_taken`.
- Ziyaret/görev zaman aralığı (API `shared.CheckTimeRange`): ziyarette `planned_at` + `planned_end_at`, görevde
  `start_at` + `due_date` (bitiş). Yeni ziyaret formunda gün + isteğe bağlı başlangıç/bitiş saati (`visitPlanBody`,
  `visitTimeIssue`; saatsiz plan UTC gece yarısı kalır), düzenleme formunda ve görev formunda `FieldDef.notBefore`
  ile "Bitiş, başlangıçtan önce olamaz". Metin `visitPlannedText` (testli). Takvim olayı `endTime`/`endDate` taşır;
  gün detayında saatli ziyaret/görevler "Gün programı" saat çizelgesinde (`logic/day_timeline.dart` yerleşim +
  çakışma sütunları, testli; `widgets/day_timeline_view.dart`). CRUD formu UTC gece yarısı kaydı gün olarak açar.
- Kademeli fiyat (`features/products/logic/price_tiers.dart`, testli; API `product/tier_logic.go` ile aynı kural):
  ürünün `price_tiers` listesi (`min_qty` → `unit_price`, ürünün para biriminde, KDV hariç). Sipariş formunda satır
  miktarı bir eşiğe ulaşınca kademe fiyatı liste fiyatının yerine geçer (forma çevrilip `unit_price` olarak gider) ve
  kampanya iskontosu (`discount_rate`) uygulanmaz; rozet "100+ kademe", liste fiyatı üstü çizili, altında sıradaki
  kademe ipucu. Paket satırlarına uygulanmaz. Ürün formunda "Kademeli fiyat" kutusu (en fazla 10, düzenlemede liste hep
  gider); fiyat alanının ipucu maliyete göre zarar etmeyeceği en düşük fiyat (`breakEvenUnitPrice`: KDV hariç maliyet,
  farklı para biriminde `/exchange-rates/latest` kuru, kuruşa yukarı), altına düşen fiyatta "Maliyetin altında" uyarısı.
  Siparişler modülü kuralı `products_module.dart` export'uyla alır.
- **Alış sonrası kart maliyeti** (API `GET /orders/:id/cost-updates`, `POST /products/costs`): onaylı/teslim alınmış
  alış siparişinde (`offersCostUpdate`) detayda "Maliyetleri güncelle"; alış onaylanınca ya da teslim alınınca kart
  maliyetinden farklı satır varsa panel kendiliğinden açılır. `widgets/cost_update_sheet.dart` (`showCostUpdateSheet`):
  kart maliyeti → fatura fiyatı (iskonto sonrası, KDV hariç; kartın para birimine API'de onay anındaki kurla çevrilmiş:
  siparişin dondurulmuş kuru + onay günündeki kur; satırda kurun tarihi `rate_date`, o gün kur yoksa `rate_fallback`),
  fark %, para birimi değişimi rozeti; yalnız farklı satırlar seçili başlar. Öneriyi API hesaplar, app yalnız seçim
  ve gövdeyi kurar (`logic/cost_updates.dart`, testli; `data/cost_update_repository.dart`). Stok ortalama maliyeti
  değişmez; kademeli fiyattaki "zarar etmeyeceği en düşük fiyat" ipucu kart maliyetini kullandığı için güncel kalır.
- Partner detayındaki "12 Ay Ciro" yalnız geçerli satışları sayar (`sale` + `confirmed`/
  `delivered`; taslak, iptal ve alış hariç) — `partners/logic/partner_revenue.dart`, API'deki
  dashboard `validSale` tanımıyla aynı.
- Satış teklifi yalnızca imzayla onaylanır: "Alışverişi Onayla" `signing` modülündeki onay
  panelini açar (uzaktan imza linki ya da ıslak imza PDF'i). Müşterinin imza sayfası
  `/imza/:token` kabuk ve giriş/onboarding yönlendirmesinin DIŞINDADIR; oturum gerektirmez.
  İmzalı PDF her zaman talepteki dondurulmuş belgeden (`SignDocument`) üretilir.
  Sipariş detayındaki imza kartı (`SignatureStatusCard`) taslakta her talebi, sonrasında (onaylı, teslim edildi,
  iptal) imzalı talebi gösterir (`signatureCardVisible`); imzalı belgeler (`signedPdfs`: uzaktan imzada imzalı
  teklif + sözleşme, ıslak imzada yüklenen belge + imzaya gönderilen teklif; opsiyonluda `selected_option_id`)
  uygulama içinde açılır (`SignedDocumentPage`), e-posta/WhatsApp ile gönderilir (`showSharePdfSheet`) ve indirilir.
  Islak imzalı dosya `FileLinks.bytes` ile geçici linkten indirilir, fotoğrafsa PDF'e sarılır (`signedFilePdf`).

## Güvenlik kuralları

- Token'lar `core/storage/token_storage.dart` üzerinden saklanır: Android'de
  `flutter_secure_storage` (Keystore). Web'de refresh token saklanmaz; API onu HttpOnly
  `hanio_rt` cookie'sinde tutar (`DioClient` web'de `X-Auth-Cookie: 1` ve
  `withCredentials` gönderir, `refreshToken` getter'ı `TokenStorage.cookieMarker` döner,
  refresh isteği boş gövdeyle gider). Başka yerde token okuma/yazma yapma; testlerde
  `TokenStorage(secureEnabled: false)`.
- Hesap silme iki adımlı: `requestDeleteCode()` → e-postadaki kodla `deleteAccount(code)`.
- Davet edilen kişi kabul edene (davet koduyla ilk giriş) kadar kullanıcı değildir; ekip
  sayfası `teamInvitations()` ile bekleyenleri "Davet bekliyor" olarak gösterir,
  `revokeInvitation` geri çeker.
- **Kurumsal giriş (davet koduyla):** `AuthRoutes.invite` (`/invite?email=`), `InvitePage`.
  Davetli e-posta + davetteki kodla tek ekranda `verify-otp` yapar; giriş ekranındaki
  "Davet kodum var" butonu ve davet mailindeki "Daveti kabul et" butonu (API `shared.InviteLink`)
  buraya gelir. Normal girişteki "Kod gönder" yeni kod ürettiği için davetteki kodu geçersiz
  kılar; davetliyi bu ekrana yönlendir. "Yeni kod gönder" `request-otp` ile davet kodunu
  yeniler. Oturumsuz açılan auth sayfaları `AuthRoutes.guestPages`; yenisini oraya ekle.
- Oturumsuz uçlar (`/public/*`) `sl<DioClient>().public` ile çağrılır (Authorization
  eklenmez). Yol parametresi olan kullanıcı girdisi (imza token'ı, id) önce biçim
  denetiminden geçer (`features/signing/logic/sign_token.dart`) ve `Uri.encodeComponent`
  ile eklenir.
- Kayıtlardan gelen URL'ler (`file_url`, ek `url`) doğrudan `launchUrl` ile açılmaz;
  `core/utils/external_url.dart` → `openExternalUrl` (yalnız http/https).
- **Özel dosyalar** (çek fotoğrafı, imzalı belge, görev eki; API `/api/v1/files/...` tabanı)
  doğrudan `Image.network`/`launchUrl` ile açılmaz: `core/widgets/private_image.dart`
  (`PrivateImage`) ve `core/network/file_links.dart` (`openFileUrl`) önce `POST /files/link`
  ile 10 dakikalık link alır, süresi dolunca yeniler. Logo/ürün/partner görselleri herkese
  açık kalır. Yeni özel klasör eklerken API `privateFolders` ile birlikte güncelle.
- `web/_headers` Cloudflare Pages güvenlik başlıklarını verir; CSP bilerek yok
  (Flutter web'i bozabilir), eklenecekse önce staging'de dene.
- Android `allowBackup="false"` kalır (token'lar yedeğe girmez).

## Push bildirimleri (FCM)

- Android + web, `lib/core/push/`. Giriş sonrası izin istenir, cihaz `register()` ile
  FCM'e kaydedilir ve `onRegistered`'dan gelen Firebase Installation ID (FID)
  `POST /push/tokens` gövdesinde `fid` olarak API'ye yazılır (`PushService.onLoggedIn`).
  API gönderimde FCM v1 `message.fid` kullanır; eski `getToken` yolu kaldırıldı. Android'de
  manifest `firebase_messaging_installation_id_enabled=true` şart. Çıkışta API
  (`/auth/logout`) kullanıcının kayıtlarını siler.
- Arka planda/kapalıyken bildirimi sistem gösterir (Android bildirim çubuğu,
  ikon `drawable-*/ic_notification.png`; web'de `web/firebase-messaging-sw.js`).
  Ön plandayken `PushService.messengerKey` üzerinden SnackBar.
- **Ayarlar:** Firebase projesi `hanio-a5157` (Android `com.murattarslan.hanio` + web
  uygulaması kayıtlı). `lib/core/push/firebase_config.dart` ve
  `web/firebase-messaging-sw.js` bu projeden doldurulmuştur; ikisi aynı kalmalı.
  `vapidKey` konsoldaki Cloud Messaging → Web Push sertifikaları "Key pair" değeridir
  (boş bırakılırsa web'de Firebase'in varsayılan anahtarı kullanılır). Bu değerler gizli değil, commit'lenir. Bir platformun ayarı boşsa o
  platformda push kapalıdır, uygulama normal çalışır. `google-services.json` ve
  Gradle google-services eklentisi GEREKMEZ (Firebase kodda `FirebaseOptions` ile başlar).
- SW'deki `firebasejs` sürümü `firebase_core_web`'in desteklediği JS SDK sürümüyle
  aynı kalmalı (paket güncellenince `supportedFirebaseJsSdkVersion`'a bak).
- Gönderim: API'deki `POST /push/send` (X-Admin-Key; e-postayla kullanıcının tüm
  cihazlarına başlık + mesaj). Ayrıntı: `hanio-api/CLAUDE.md` → "Elle push bildirimi gönderme".
- **Bildirim kutusu** `features/notifications` (`/home/notifications`, tercihler
  `/home/notifications/prefs`). API olay bildirimlerini (teklif imzalandı/reddedildi, günlük rapor,
  her gün 14:00 tahsilat hatırlatması `collection.reminder`, KDV taslağı `tax.vat`, hak azalıyor `credits.low`) kutuya yazar ve push `data`'sına `target_type` + `target_id` koyar.
- **Dokununca yönlendirme:** `PushService.opened` (Android `onMessageOpenedApp` /
  `getInitialMessage`, ön planda SnackBar "Aç") `main.dart`'ta dinlenir ve
  `notificationLocation(...)` ile hedefe gidilir. Kutudaki kayıt da aynı fonksiyonu
  kullanır (`logic/notification_target.dart`). Web'de arka plan tıklaması SW'de
  `fcm_options.link`'i açar; API'deki `webLink` ile bu eşleme aynı kalmalı.
- **Günlük rapor** (`report.daily`, hafta içi 10:00): içerik kaydın `data`'sındadır
  (`data/daily_report.dart`). Hedef `target_type = report` ve id bildirimin kendi id'sidir
  (push'ta `notification_id`). Kayıt `/home/notifications/:id` (`DailyReportPage`) ile açılır.
  Bu rota `prefs`'ten sonra tanımlanır.
- **Tahsilat hatırlatması** (`collection.reminder`): hedef `target_type = collections` (id yok,
  `notification_target.dart` `_pageTargets`) → `PaymentRoutes.collections`. İçerik kaydın `data`'sında.
- **Rozet:** global `UnreadBadgeCubit` (`main.dart`). Girişte, uygulama öne gelince,
  ön plan push'unda ve okundu işlemlerinden sonra güncellenir. Kabuktaki zil bunu gösterir.

## Bağımlılıklar

- Yeni paket eklemeden önce gerçekten gerekli mi diye düşün. Ekliyorsan
  `pubspec.yaml`'a neden gerektiğini kısa yorumla yaz.
- `image: ">=4.1.0 <4.11.0"` sabitlemesi bilerek konmuş (pdf uyumu; Flutter 3.35.5 döneminde).
  Kaldırmadan önce pdf/printing ile dene.
- Yeni asset → `pubspec.yaml` `assets` listesine ekle.

## Git ve sürüm

- Commit mesajı: Conventional Commits, Türkçe, ASCII (ör.
  `feat(orders): ...`, `fix(partners): ...`, `chore: surum 0.1.7`).
- Kapsam (scope) ilgili feature/modül adıdır.
- Sürüm `pubspec.yaml` `version:` alanında. Sürüm artışı ayrı bir
  `chore: surum x.y.z` commit'i olarak yapılır. Build numarasını CI üretir.
- `master`'a push → web otomatik olarak Cloudflare Pages'e deploy olur. `v*`
  tag'i → Play internal. Bu yüzden doğrudan `master`'a push etme, PR aç.
- Push'tan önce `flutter analyze` ve `flutter test` temiz olmalı.
- CI (`.github/workflows/ci.yml`) her PR'da format, analiz ve tüm testleri (UX kural testi, `test/layout` düzen
  matrisi: 320/360/1280 px × açık/koyu × 1.0/1.3 yazı ölçeği, golden'lar) ve `widgetbook/`'u çalıştırır. Yeni ekran
  `test/layout`'a eklenir; ortak bileşen değişince golden'ları `flutter test --update-goldens test/layout` ile yenile.
  Yeni ortak bileşen `widgetbook/`'a kullanım örneği alır.
- `android/key.properties`, `*.jks` ve diğer gizli dosyaları asla commit'leme.

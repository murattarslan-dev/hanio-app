---
name: hanio-architecture
description: >-
  Hanio (hanio_app) Flutter istemcisinin mimari kurallarını ve yapı taşlarını
  özetler. Bu projede YENİ ekran/rota/özellik eklerken, navigasyon yazarken,
  tema/renk kullanırken ya da bir modülü değiştirirken MUTLAKA önce bunu oku.
  Amaç: mevcut mimariyi (modül yalıtımı, tek palet, sabit kabuk, nested routing)
  bozmadan geliştirme yapmak. Tetikleyiciler: "hanio", "hanio_app", yeni ekran,
  yeni modül, routing, navigasyon, tema, renk, app_shell, appbar, hub, palette.
---

# Hanio (hanio_app) — Mimari Rehberi

Flutter mobil/web istemci. Backend ayrı klasörlerdedir: `hanio-api`, `hanio-db`.
Bu skill yalnızca **istemci (hanio-app)** mimarisini kapsar.

> **Altın kural:** Bir şeyi değiştirmeden önce "bu değişiklik yalnızca ilgili
> modülün klasörüne mi dokunuyor?" diye sor. Cevap hayırsa, muhtemelen yanlış
> katmandasın.

---

## 1. Katman haritası

```
lib/
  main.dart                      # Composition root. MaterialApp.router +
                                 # MultiBlocProvider(Auth, Settings).
                                 # MaterialApp.builder ZEMİN + kağıt dokusunu verir
                                 # (scaffold'lar saydam; doku her ekranın arkasında).
  config/
    module_registry.dart         # kModuleConfigs: generic CRUD modül tanımları
                                 # (key, title, icon, color, fields, canWrite).
  core/
    router/
      app_router.dart            # SADECE TOPLAYICI. Modüllerin route fonksiyonlarını
                                 # (...partnerRoutes() vb.) /home altında toplar.
                                 # HİÇBİR modül SAYFASINI import etmez.
      route_transitions.dart     # fadePage(state, child, {key}) — ortak geçiş.
    shell/
      app_shell.dart             # SABİT KABUK: tek dış appbar + alt "hub".
      app_sidebar.dart           # Geniş ekran (web) sol menü.
    theme/app_theme.dart         # TEK PALET: AppPalette / context.palette.
    network/                     # DioClient, crud_api, api_error.
    di/locator.dart              # get_it (sl): TokenStorage, DioClient, AuthRepository.
    storage/ responsive/ widgets/ config/   # token_storage, isWide, ortak widget'lar, env.
  features/<modul>/              # Feature-yalıtımlı modüller (aşağıya bak).
```

---

## 2. Üç temel ilke (bunları bozma)

### 2A. Modül yalıtımı — her modül kendi klasöründe kendini açar
Her `features/<modul>/` dizininde **tek bir dış yüzey dosyası** vardır:
`<modul>_module.dart`. İçinde SADECE şunlar:

```dart
// features/partners/partners_module.dart
class PartnerRoutes {                        // path'ler TEK KAYNAK, yalnız burada
  static const list   = '/home/m/customers';
  static const create = '/home/m/customers/new';
  static String detail(String id) => '/home/m/customers/$id';
  static String edit(String id)   => '/home/m/customers/$id/edit';
}

List<RouteBase> partnerRoutes() => [          // /home ALTINA eklenecek rota ağacı
  GoRoute(path: 'm/customers', pageBuilder: (_, s) => fadePage(s, const PartnersListPage(), key: 'm-customers'),
    routes: [ /* new, :id (+ edit) */ ]),
];

extension PartnerNav on BuildContext {        // navigasyon = extension metod
  void goPartners()             => this.go(PartnerRoutes.list);
  void goPartnerDetail(String id) => this.go(PartnerRoutes.detail(id));
  // ...
}
```

Modül klasörünün geri kalanı: `data/` (repository + model), `logic/` (cubit),
`presentation/` (list/detail/form sayfaları + widget'lar).

### 2B. Tek palet — renk/gölge yalnızca `context.palette`
`app_theme.dart` içindeki `AppPalette` tek kaynaktır. Token'lar:
`primary, primaryVariant, accent, background, surface, onPrimary, onSurface,
primaryTint, danger, dangerBg, shadowSm, shadowMd`. Açık + koyu tema.

- Erişim: `context.palette.primary` (veya `Theme.of(context).extension<AppPalette>()`).
- **Yeni renk sistemi ekleme, ekrana hex gömme.** İhtiyaç varsa palete token ekle,
  yine `context.palette`'ten ver. (Eski `AppColors`/`HanioTokens`/`HanioThemeX`
  KALDIRILDI — geri getirme.)
- `ColorScheme` de bu paletten türetilir; standart Material bileşenleri (buton,
  input) otomatik uyumlu.

### 2C. Sabit kabuk — ekranlar SADECE body çizer
`app_shell.dart` şunları sağlar ve **değişmez / ekranlarda tekrarlanmaz**:
- **Tek dış appbar** (teal). Home'da logo+"Hanio", diğer ekranlarda geri+başlık.
  Başlık `_shellTitleFor(location)` ile konumdan üretilir; konum
  `GoRouterState.of(context).uri.path` ile CANLI okunur (pop'ta da güncellenir).
- **Alt "hub"**: yüzen "Anasayfa" + ızgara butonu → modal bottom sheet (modül +
  hızlı işlem menüsü).

Dolayısıyla sayfalar:
- `Scaffold(body: ...)` döndürür — **AppBar YOK, bottomNavigationBar YOK**.
- FAB kullanabilir. Liste/detay aksiyonları (ekle/düzenle/sil, import-export,
  kısayollar) gövdede durur (`core/widgets/page_action_bar.dart` ya da inline),
  appbar'a konmaz.
- İçeriğin alttaki yüzen hub'ı geçmesi için **alt boşluk** bırak (ör. mobilde
  `ListView` padding bottom ≈ 116).

---

## 3. Routing kuralları

- Rota ağacı **`/home` altında nested**. Ağaç: `home → liste → detay/form`.
  Böylece hem appbar-geri hem donanım-geri native çalışır (ekstra PopScope yok).
- Modül route dosyalarında path'ler **relative**: `path: 'm/customers'`, alt
  rotalar `'new'`, `':id'`, `'edit'`. Tam URL `/home/m/customers/...` olur.
- Auth rotaları (`/splash /login /register /otp`) kabuğun DIŞINDA, üst seviyede
  (`features/auth/auth_module.dart` → `authRoutes()`).
- Generic CRUD `m/:key` **EN SONDA** (özel rotalar önce eşleşsin).
- `app_router.dart`'a yalnızca yeni bir modül eklerken dokunulur: `/home`
  children listesine `...yeniRoutes()` eklenir. Var olan modülün rotasını
  değiştirmek app_router'a DOKUNMAZ.

---

## 4. Navigasyon kuralları

- **Asla ham string ile gitme.** `context.go('/home/m/customers/$id')` ❌
- Modülün nav extension'ını kullan: `context.goPartnerDetail(id)` ✅
- Modüller arası geçiş → hedef modülün `<modul>_module.dart`'ını import et ve
  extension'ını çağır (açık, tipli bağımlılık). Ör. lead detayından partnere:
  `import '../../partners/partners_module.dart';` sonra `context.goPartnerDetail(id)`.
- Home'a: `context.goHome()` (dashboard_module). Auth: `context.goLogin()`,
  `context.pushRegister()`, `context.goOtp(email)`.
- id interpolasyonu: `context.goPartnerDetail('${m['id']}')` (String'e çevir).
- Form'dan await'li create için push varyantı: `context.pushNewPayment()` gibi.
- Kabuk/dashboard'daki **generic launcher**'lar (kModuleConfigs üzerinden dönen
  `c.route` listeleri) dinamik kalır; sabit kısayollar Route sabitlerini
  referans alır (`VisitRoutes.list` gibi).

---

## 5. Durum yönetimi & DI

- **Bloc/Cubit**: her ekranın cubit'i sayfada `BlocProvider(create: (_) => XCubit(XRepository()))`
  ile kurulur. Global cubit'ler (Auth, Settings) `main.dart`'ta MultiBlocProvider.
- **DI (get_it, `sl`)**: `core/di/locator.dart` yalnızca çekirdek singleton'ları
  tutar (TokenStorage, DioClient, AuthRepository). Modül repository'leri argümansız
  kurulur (`PartnerRepository()`) ve bağımlılıklarını (DioClient) içeride `sl`'den
  çözer. Yani modül DI'ı büyük ölçüde merkezi değildir — böyle kalsın.

---

## 6. Zemin dokusu (kağıt) mekanizması

- `scaffoldBackgroundColor: Colors.transparent`. Zemin rengi + doku
  `MaterialApp.builder`'da `DecoratedBox(color: palette.background, image: hay)`.
- Açık tema: `assets/textures/hay.png` (opak kremsi grain). Koyu tema:
  `assets/textures/hay_dark.png` (saydam grain). Seçim `isDark ? hay_dark : hay`.
- **Ekranlarda opak zemin verme** (dokuyu kapatır). Kartlar için
  `context.palette.surface` kullan. Hub sheet'i de aynı dokuyu uygular.
- Yeni asset eklersen `pubspec.yaml` assets'e ekle + `flutter pub get` + full restart.

---

## 7. Reçeteler (nasıl yapılır)

**Bir modüle yeni ekran ekle** → SADECE o modülün klasörü:
1. Sayfayı `features/<m>/presentation/` altına yaz (appbar'sız, `context.palette`).
2. `<modul>_module.dart`'a: `XRoutes`'a path, `xRoutes()`'a GoRoute, `XNav`'a
   nav metodu ekle.
3. Çağrı yerlerinde `context.goX(...)` kullan. app_router'a DOKUNMA.

**Yeni modül ekle**:
1. `features/x/x_module.dart` (XRoutes + xRoutes() + XNav) + data/logic/presentation.
2. `app_router.dart` `/home` children'a `...xRoutes()` ekle (özel; generic'ten önce).
3. Generic CRUD kullanıyorsa / launcher'larda görünecekse `kModuleConfigs`'a
   `ModuleConfig` ekle.

**Renk/tema değişikliği** → yalnız `app_theme.dart` (`AppPalette`). Ekranlar
otomatik alır.

**Kabuk (appbar/hub) değişikliği** → yalnız `app_shell.dart`. Ekranlar bunu
bilmez, tekrarlamaz.

---

## 8. Sık hatalar (yapma)

- Sayfaya `AppBar` koymak / geri butonu gömmek → kabuk zaten veriyor.
- `context.go('/home/...')` ham string → nav extension kullan.
- Yeni renk sınıfı / hex → `context.palette`.
- Modülün rotasını değiştirmek için `app_router.dart`'ı düzenlemek → modül
  dosyasına dokun, app_router yalnız toplayıcı.
- Opak scaffold/zemin → kağıt dokusunu gizler.
- `m/:key` generic rotasını özel rotalardan önce koymak → eşleşme bozulur.

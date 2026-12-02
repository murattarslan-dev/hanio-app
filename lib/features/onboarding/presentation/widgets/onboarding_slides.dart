import 'package:material_ui/material_ui.dart';

import '../../../../l10n/l10n.dart';

/// Tek bir onboarding slaytinin icerigi. Gorseller gercek uygulama
/// ekranlarinin (mock veriyle doldurulmus) ekran goruntuleridir:
/// [webImage] genis duzende tarayici cercevesinde, [mobileImage] dar duzende
/// telefon cercevesinde gosterilir. Ikisi de bossa marka paneli cizilir.
class OnboardingSlide {
  const OnboardingSlide({
    required this.eyebrow,
    required this.title,
    required this.body,
    this.bullets = const [],
    this.webImage,
    this.mobileImage,
  });

  final String eyebrow;
  final String title;
  final String body;
  final List<(IconData, String)> bullets;
  final String? webImage;
  final String? mobileImage;

  bool get isBrand => webImage == null && mobileImage == null;
}

/// Slaytlar; metinler lib/l10n/parts/onboarding.arb.
List<OnboardingSlide> onboardingSlides(AppLocalizations l) => [
      OnboardingSlide(
        eyebrow: l.onboardingWelcomeEyebrow,
        title: l.onboardingWelcomeTitle,
        body: l.onboardingWelcomeBody,
        bullets: [
          (Icons.people_alt_outlined, l.onboardingWelcomeBullet1),
          (Icons.receipt_long_outlined, l.onboardingWelcomeBullet2),
          (Icons.phone_android_outlined, l.onboardingWelcomeBullet3),
        ],
      ),
      OnboardingSlide(
        eyebrow: l.onboardingOverviewEyebrow,
        title: l.onboardingOverviewTitle,
        body: l.onboardingOverviewBody,
        bullets: [
          (Icons.bar_chart_rounded, l.onboardingOverviewBullet1),
          (Icons.checklist_rounded, l.onboardingOverviewBullet2),
          (Icons.currency_exchange_rounded, l.onboardingOverviewBullet3),
        ],
        webImage: 'assets/onboarding/dashboard_web.png',
        mobileImage: 'assets/onboarding/dashboard_mobile.png',
      ),
      OnboardingSlide(
        eyebrow: l.onboardingOrdersEyebrow,
        title: l.onboardingOrdersTitle,
        body: l.onboardingOrdersBody,
        bullets: [
          (Icons.local_shipping_outlined, l.onboardingOrdersBullet1),
          (Icons.account_balance_wallet_outlined, l.onboardingOrdersBullet2),
          (Icons.warning_amber_rounded, l.onboardingOrdersBullet3),
        ],
        webImage: 'assets/onboarding/orders_web.png',
        mobileImage: 'assets/onboarding/orders_mobile.png',
      ),
      OnboardingSlide(
        eyebrow: l.onboardingFieldEyebrow,
        title: l.onboardingFieldTitle,
        body: l.onboardingFieldBody,
        bullets: [
          (Icons.account_balance_outlined, l.onboardingFieldBullet1),
          (Icons.place_outlined, l.onboardingFieldBullet2),
          (Icons.task_alt_rounded, l.onboardingFieldBullet3),
        ],
        webImage: 'assets/onboarding/partner_web.png',
        mobileImage: 'assets/onboarding/partner_mobile.png',
      ),
    ];

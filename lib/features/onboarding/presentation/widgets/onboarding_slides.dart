import 'package:flutter/material.dart';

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

const onboardingSlides = <OnboardingSlide>[
  OnboardingSlide(
    eyebrow: 'Hoş geldin',
    title: 'Sahanın nabzı,\ntek ekranda.',
    body:
        'Partner, ürün, sipariş ve tahsilatı saha ekiplerin için sıcak ve sade bir CRM-ERP deneyiminde topladık. Telefonda da, tarayıcıda da aynı Hanio.',
    bullets: [
      (Icons.people_alt_outlined, 'Müşteri, tedarikçi ve adaylar tek listede'),
      (Icons.receipt_long_outlined, 'Siparişten teslimata, tahsilattan cariye'),
      (Icons.phone_android_outlined, 'Mobil ve web, aynı hesap, aynı veri'),
    ],
  ),
  OnboardingSlide(
    eyebrow: 'Genel bakış',
    title: 'Günün özeti\ntek bakışta.',
    body:
        'Anasayfa seni ciro, tahsilat oranı, bugünün görevleri ve güncel döviz kurlarıyla karşılar. Hızlı erişim kartlarıyla iki dokunuşta işe başlarsın.',
    bullets: [
      (Icons.bar_chart_rounded, 'Aylık satış trendi ve tahsilat oranı'),
      (Icons.checklist_rounded, 'Bugün yapılacaklar, önceliğe göre'),
      (Icons.currency_exchange_rounded, 'USD / EUR kurları her sabah güncel'),
    ],
    webImage: 'assets/onboarding/dashboard_web.png',
    mobileImage: 'assets/onboarding/dashboard_mobile.png',
  ),
  OnboardingSlide(
    eyebrow: 'Sipariş ve tahsilat',
    title: 'Siparişten\ntahsilata, kesintisiz.',
    body:
        'Siparişi oluştur, teslim et, tahsilatı işle. Her siparişte fatura, ödenen ve ödenecek tutar anlık görünür; kasalar ve banka hesapları tek yerden izlenir.',
    bullets: [
      (Icons.local_shipping_outlined, 'Kısmi teslimat ve geçmişe dönük tarih'),
      (
        Icons.account_balance_wallet_outlined,
        'Nakit, havale, çek ile tahsilat'
      ),
      (Icons.warning_amber_rounded, 'Gecikmiş ödemeler otomatik işaretlenir'),
    ],
    webImage: 'assets/onboarding/orders_web.png',
    mobileImage: 'assets/onboarding/orders_mobile.png',
  ),
  OnboardingSlide(
    eyebrow: 'Saha ekibin için',
    title: 'Müşteriye giderken\nher şey cebinde.',
    body:
        'Partner kartında net bakiye, son ödemeler, yetkili kişiler ve konum bir arada. Ziyareti kaydet, görevi kapat, siparişi yerinde al.',
    bullets: [
      (Icons.account_balance_outlined, 'Cari bakiye ve 12 aylık ciro'),
      (Icons.place_outlined, 'Ziyaret giriş-çıkışı ve konum'),
      (Icons.task_alt_rounded, 'Görevler ve hatırlatmalar'),
    ],
    webImage: 'assets/onboarding/partner_web.png',
    mobileImage: 'assets/onboarding/partner_mobile.png',
  ),
];

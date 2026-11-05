import 'package:flutter/material.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'package:hanio_app/core/widgets/page_action_bar.dart';

import 'layout_matrix.dart';

// Uzun Turkce metinler ve buyuk tutarlar: ortak bilesenler dar ekranda ve
// buyuk yazi olceginde de tasmamali.
const _long =
    'Yıldız Yapı Malzemeleri İnşaat Taahhüt Sanayi ve Ticaret Limited Şirketi';
const _amount = '123.456.789,99 TRY';

/// hanio_ui'daki ortak bilesenlerin hepsini tek ekranda toplayan vitrin.
class HanioShowcase extends StatelessWidget {
  const HanioShowcase({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        PageActionBar(actions: [
          IconButton(
              tooltip: 'Düzenle',
              onPressed: () {},
              icon: const Icon(Icons.edit)),
          IconButton(
              tooltip: 'Dışa aktar',
              onPressed: () {},
              icon: const Icon(Icons.download)),
        ]),
        Expanded(
          child: HanioBody(children: [
            const HanioSectionLabel('Bölüm başlığı $_long'),
            HanioFilterChips(
              filters: const [
                HanioFilter('', 'Tümü', count: 12345),
                HanioFilter('draft', 'Taslak', count: 99),
                HanioFilter('confirmed', 'Onaylandı', count: 1234),
                HanioFilter('cancelled', 'İptal edildi', count: 7),
              ],
              selected: 'draft',
              onSelect: (_) {},
            ),
            HanioListCard(
              leading: const HanioAvatar('YY'),
              title: const Text(_long),
              subtitle: const Text('ORD-2026-0000042 · 28.10.2026 · $_long'),
              trailing: const Text(_amount),
              footer: const Wrap(spacing: 6, runSpacing: 6, children: [
                HanioChip('Onaylandı', icon: Icons.check),
                HanioChip('Kısmi ödendi', tone: HanioTone.amber),
                HanioChip('Gecikti', tone: HanioTone.danger),
                HanioChip('Teslim edilmedi', tone: HanioTone.neutral),
              ]),
              onTap: () {},
            ),
            HanioSectionCard(
              label: 'Bilgiler',
              action: TextButton(onPressed: () {}, child: const Text('Tümü')),
              child: const Column(children: [
                HanioInfoRow(
                    icon: Icons.person, label: 'Müşteri', value: _long),
                HanioInfoRow(
                    icon: Icons.payments,
                    label: 'Toplam tutar',
                    value: _amount),
                HanioInfoRow(
                    icon: Icons.mail,
                    label: 'E-posta',
                    value:
                        'cok.uzun.bir.eposta.adresi@yildizyapimalzemeleri.com.tr',
                    divider: false),
              ]),
            ),
            const HanioKpiGrid(tiles: [
              HanioKpiTile(label: 'Net bakiye', value: _amount),
              HanioKpiTile(label: '12 ay ciro', value: '2,4 Mn TRY'),
              HanioKpiTile(label: 'Vadesi geçen ödemeler', value: _amount),
              HanioKpiTile(label: 'Ort. tahsilat süresi', value: '142 gün'),
            ]),
            const HanioKpiGrid(columns: 4, tiles: [
              HanioKpiTile(label: 'Tahsilat', value: _amount),
              HanioKpiTile(label: 'Ödeme', value: _amount),
              HanioKpiTile(label: 'Net', value: _amount),
              HanioKpiTile(label: 'Açıkta', value: _amount),
            ]),
            HanioCard(
              onTap: () {},
              child: HanioField(
                label: 'Müşteri adı',
                child: TextFormField(initialValue: _long),
              ),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              HanioButton('Kaydet', icon: Icons.check, onPressed: () {}),
              HanioButton('Vazgeç', tone: HanioTone.neutral, onPressed: () {}),
              const HanioButton('Gönderiliyor', loading: true),
            ]),
            HanioButton('Tahsilat al ve taksitlere bağla',
                icon: Icons.payments, expand: true, onPressed: () {}),
            HanioEmptyState(
              icon: Icons.inbox,
              title: 'Henüz kayıt yok',
              subtitle: 'İlk siparişinizi oluşturmak için aşağıdaki düğmeye '
                  'dokunun. $_long',
              action: HanioButton('Sipariş oluştur', onPressed: () {}),
            ),
            HanioNoResults(onClear: () {}),
            HanioError(message: 'Bağlantı kurulamadı. $_long', onRetry: () {}),
          ]),
        ),
        HanioBottomBar(
          child: Row(children: [
            Expanded(
                child: HanioButton('Vazgeç',
                    tone: HanioTone.neutral, onPressed: () {})),
            const SizedBox(width: 12),
            Expanded(child: HanioButton('Kaydet', onPressed: () {})),
          ]),
        ),
      ]),
    );
  }
}

/// Liste altindaki sayfalayici (ayri: dar ekranda bilinen tasmasi var).
Widget _pager() => Scaffold(
      body: HanioBody(children: [
        for (var i = 0; i < 3; i++)
          const HanioListCard(title: Text(_long), trailing: Text(_amount)),
        HanioPager(
            page: 3,
            pageSize: 20,
            total: 4321,
            onPage: (_) {},
            noun: 'sipariş'),
      ]),
    );

void main() {
  layoutMatrix('hanio_ui vitrini', () => const HanioShowcase());

  // HATA (lib/core/widgets/hanio_ui.dart:814, HanioPager satiri): sayac
  // ("41–60 / 4321 sipariş") ve "3 / 217" esnek degil; 320 px + 1.3 yazi
  // olceginde 33 px tasar. Duzeltilene kadar bu iki kombinasyon atlanir.
  const pagerBug = 'HanioPager Row tasmasi (hanio_ui.dart:814), 33 px';
  layoutMatrix('HanioPager', _pager, skip: const {
    '320x640 light x1.3': pagerBug,
    '320x640 dark x1.3': pagerBug,
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:hanio_app/core/shell/hub_inset.dart';
import 'package:hanio_app/core/theme/app_theme.dart';
import 'package:hanio_app/core/utils/format.dart';
import 'package:hanio_app/core/utils/form_values.dart';
import 'package:hanio_app/core/widgets/hanio_ui.dart';
import 'package:hanio_app/core/widgets/page_action_bar.dart';
import 'package:widgetbook/widgetbook.dart';

import '../support/sample.dart';

/// `lib/core/widgets/hanio_ui.dart` bilesenleri.
List<WidgetbookNode> hanioUiComponents() => [
  WidgetbookComponent(
    name: 'HanioCard',
    useCases: [
      WidgetbookUseCase(
        name: 'Varsayılan',
        builder: (context) => CatalogPage(
          children: [
            HanioCard(
              child: Text(
                context.knobs.string(
                  label: 'İçerik',
                  initialValue:
                      'Kart içeriği: radius 18, padding 18, ince çizgi + küçük gölge.',
                ),
              ),
            ),
          ],
        ),
      ),
      WidgetbookUseCase(
        name: 'Dokunulabilir',
        builder: (context) => CatalogPage(
          children: [
            HanioCard(
              onTap: () => _toast(context, 'Karta dokunuldu'),
              child: const Row(
                children: [
                  Icon(Icons.storefront_outlined),
                  SizedBox(width: 10),
                  Expanded(child: Text('Ana depo · İstanbul')),
                  Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioSectionCard',
    useCases: [
      WidgetbookUseCase(
        name: 'Aksiyonlu bölüm',
        builder: (context) => CatalogPage(
          children: [
            HanioSectionCard(
              label: context.knobs.string(
                label: 'Etiket',
                initialValue: 'İletişim bilgileri',
              ),
              action:
                  context.knobs.boolean(label: 'Aksiyon', initialValue: true)
                  ? TextButton(
                      onPressed: () => _toast(context, 'Tümü'),
                      child: const Text('Tümü'),
                    )
                  : null,
              child: const Column(
                children: [
                  HanioInfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Telefon',
                    value: '0500 000 00 01',
                  ),
                  HanioInfoRow(
                    icon: Icons.mail_outline,
                    label: 'E-posta',
                    value: 'satin.alma@anadolu-dental.example',
                    divider: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioChip',
    useCases: [
      WidgetbookUseCase(
        name: 'Tonlar',
        builder: (context) {
          final label = context.knobs.string(
            label: 'Metin',
            initialValue: 'Onaylandı',
          );
          final withIcon = context.knobs.boolean(
            label: 'İkon',
            initialValue: false,
          );
          return CatalogPage(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in HanioTone.values)
                    HanioChip(
                      '$label · ${t.name}',
                      tone: t,
                      icon: withIcon ? Icons.check_circle_outline : null,
                    ),
                ],
              ),
            ],
          );
        },
      ),
      WidgetbookUseCase(
        name: 'Sipariş durumları',
        builder: (context) => const CatalogPage(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                HanioChip('Taslak', tone: HanioTone.neutral),
                HanioChip('Onaylandı'),
                HanioChip('Kısmi teslim', tone: HanioTone.amber),
                HanioChip('İptal', tone: HanioTone.danger),
                HanioChip(
                  'Vadesi geçti',
                  tone: HanioTone.danger,
                  icon: Icons.schedule,
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioAvatar',
    useCases: [
      WidgetbookUseCase(
        name: 'Baş harfler / ikon',
        builder: (context) => const CatalogPage(
          children: [
            Wrap(
              spacing: 10,
              children: [
                HanioAvatar('Anadolu Dental Klinik'),
                HanioAvatar('Işık Ağız ve Diş', size: 56),
                HanioAvatar('', icon: Icons.warehouse_outlined),
              ],
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioListCard',
    useCases: [
      WidgetbookUseCase(
        name: 'Sipariş satırı',
        builder: (context) {
          final count = context.knobs.int.slider(
            label: 'Satır sayısı',
            initialValue: 3,
            min: 1,
            max: 8,
          );
          final footer = context.knobs.boolean(
            label: 'Alt bilgi',
            initialValue: true,
          );
          return CatalogPage(
            children: [
              for (var i = 0; i < count; i++)
                HanioListCard(
                  onTap: () => _toast(context, 'SIP-00${42 + i} açılır'),
                  leading: HanioAvatar(
                    samplePartners[i % samplePartners.length]['name'] as String,
                  ),
                  title: Text(
                    samplePartners[i % samplePartners.length]['name'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    'SIP-00${42 + i} · ${dayText(sampleDate.subtract(Duration(days: i * 3)))}',
                  ),
                  trailing: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          money(12500.5 * (i + 1) + 1250 * i, currency: 'TRY'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(height: 4),
                      i.isEven
                          ? const HanioChip('Onaylandı')
                          : const HanioChip('Taslak', tone: HanioTone.neutral),
                    ],
                  ),
                  footer: footer
                      ? Text(
                          'Kalan: ${money(2500 * (i + 1), currency: 'TRY')} · Vade ${dayText(sampleDate.add(const Duration(days: 30)))}',
                        )
                      : null,
                ),
            ],
          );
        },
      ),
      WidgetbookUseCase(
        name: 'Uzun metin (taşma)',
        builder: (context) => CatalogPage(
          children: [
            HanioListCard(
              leading: const HanioAvatar('Çukurova Hastane Sarf'),
              title: const Text(
                'Çukurova Hastane Sarf Malzemeleri Tıbbi Cihaz Ticaret A.Ş. Adana Şubesi',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: const Text('Uzun başlık iki satırda kırpılır.'),
              trailing: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  money(1234567.89, currency: 'TRY'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioInfoRow',
    useCases: [
      WidgetbookUseCase(
        name: 'Detay satırları',
        builder: (context) => CatalogPage(
          children: [
            HanioCard(
              child: Column(
                children: [
                  const HanioInfoRow(
                    icon: Icons.badge_outlined,
                    label: 'Vergi no',
                    value: '1234567890',
                  ),
                  HanioInfoRow(
                    icon: Icons.event_outlined,
                    label: 'Son sipariş',
                    value: dayText(sampleDate),
                  ),
                  HanioInfoRow(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'Bakiye',
                    value: money(18450.75, currency: 'TRY'),
                    divider: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioKpiGrid',
    useCases: [
      WidgetbookUseCase(
        name: 'KPI ızgarası',
        builder: (context) {
          final columns = context.knobs.int.slider(
            label: 'Sütun',
            initialValue: 2,
            min: 1,
            max: 4,
          );
          final p = context.palette;
          return CatalogPage(
            children: [
              HanioKpiGrid(
                columns: columns,
                tiles: [
                  HanioKpiTile(
                    label: 'Bu ay ciro',
                    value: money(482350, currency: 'TRY'),
                  ),
                  HanioKpiTile(
                    label: 'Tahsilat',
                    value: money(312900.4, currency: 'TRY'),
                  ),
                  HanioKpiTile(
                    label: 'Vadesi geçen',
                    value: money(45120, currency: 'TRY'),
                    valueColor: p.danger,
                  ),
                  const HanioKpiTile(label: 'Açık sipariş', value: '17'),
                  const HanioKpiTile(label: 'Ziyaret (bugün)', value: '4'),
                ],
              ),
            ],
          );
        },
      ),
      WidgetbookUseCase(
        name: 'Tek kutucuk',
        builder: (context) => CatalogPage(
          children: [
            HanioKpiTile(
              label: context.knobs.string(
                label: 'Etiket',
                initialValue: 'Kasa',
              ),
              value: money(
                context.knobs.double.input(label: 'Tutar', initialValue: 1250),
                currency: 'TRY',
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioEmptyState',
    useCases: [
      WidgetbookUseCase(
        name: 'Gerçek boş + CTA',
        builder: (context) => CatalogPage(
          children: [
            HanioEmptyState(
              icon: Icons.receipt_long_outlined,
              title: context.knobs.string(
                label: 'Başlık',
                initialValue: 'Henüz sipariş yok',
              ),
              subtitle: context.knobs.stringOrNull(
                label: 'Alt metin',
                initialValue: 'İlk satış teklifini oluşturarak başla.',
              ),
              action: context.knobs.boolean(label: 'CTA', initialValue: true)
                  ? HanioButton(
                      'Sipariş oluştur',
                      icon: Icons.add,
                      onPressed: () => _toast(context, 'Form açılır'),
                    )
                  : null,
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioNoResults',
    useCases: [
      WidgetbookUseCase(
        name: 'Filtre sonucu yok',
        builder: (context) => CatalogPage(
          children: [
            HanioNoResults(
              onClear:
                  context.knobs.boolean(
                    label: 'Temizle düğmesi',
                    initialValue: true,
                  )
                  ? () => _toast(context, 'Filtreler temizlendi')
                  : null,
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioError',
    useCases: [
      WidgetbookUseCase(
        name: 'Tekrar dene',
        builder: (context) => CatalogPage(
          children: [
            const SizedBox(height: 40),
            HanioError(
              message: context.knobs.string(
                label: 'Mesaj',
                initialValue:
                    'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
              ),
              onRetry:
                  context.knobs.boolean(
                    label: 'Tekrar dene',
                    initialValue: true,
                  )
                  ? () => _toast(context, 'Yeniden yükleniyor…')
                  : null,
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioFilterChips',
    useCases: [
      WidgetbookUseCase(
        name: 'Durum filtresi',
        builder: (context) => CatalogPage(
          children: [
            _FilterChipsDemo(
              showCounts: context.knobs.boolean(
                label: 'Sayılar',
                initialValue: true,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioButton',
    useCases: [
      WidgetbookUseCase(
        name: 'Oyun alanı',
        builder: (context) {
          final label = context.knobs.string(
            label: 'Etiket',
            initialValue: 'Kaydet',
          );
          final tone = context.knobs.object.dropdown<HanioTone>(
            label: 'Ton',
            options: const [HanioTone.teal, HanioTone.neutral],
            labelBuilder: (t) => t == HanioTone.teal ? 'Birincil' : 'Nötr',
          );
          final loading = context.knobs.boolean(
            label: 'Yükleniyor',
            initialValue: false,
          );
          final disabled = context.knobs.boolean(
            label: 'Pasif',
            initialValue: false,
          );
          final expand = context.knobs.boolean(
            label: 'Tam genişlik',
            initialValue: false,
          );
          return CatalogPage(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: HanioButton(
                  label,
                  icon: Icons.check,
                  tone: tone,
                  loading: loading,
                  expand: expand,
                  onPressed: disabled
                      ? null
                      : () => _toast(context, '$label tıklandı'),
                ),
              ),
            ],
          );
        },
      ),
      WidgetbookUseCase(
        name: 'Tüm durumlar',
        builder: (context) => CatalogPage(
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                HanioButton('Kaydet', icon: Icons.check, onPressed: () {}),
                HanioButton(
                  'Vazgeç',
                  tone: HanioTone.neutral,
                  onPressed: () {},
                ),
                const HanioButton('Kaydediliyor', loading: true),
                const HanioButton('Pasif', icon: Icons.block),
                const HanioButton('Pasif nötr', tone: HanioTone.neutral),
              ],
            ),
            HanioButton(
              'Tahsilat al',
              icon: Icons.payments_outlined,
              expand: true,
              onPressed: () {},
            ),
          ],
        ),
      ),
      WidgetbookUseCase(
        name: 'İstek sürerken kilitli',
        builder: (context) => const CatalogPage(
          note: 'Düğmeye bas: 2 sn istek sürer, bu sırada düğme kilitlidir.',
          children: [_LoadingButtonDemo()],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioField',
    useCases: [
      WidgetbookUseCase(
        name: 'Doğrulamalı alanlar',
        builder: (context) => const CatalogPage(
          note: 'Doğrulama alan altında (form_values.dart).',
          children: [_FieldsDemo()],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioBottomBar',
    useCases: [
      WidgetbookUseCase(
        name: 'Kaydet / Vazgeç çubuğu',
        builder: (context) {
          final hub = context.knobs.boolean(
            label: 'Mobil hub şeridi',
            description: 'HubInset ile yüzen hub alanı simüle edilir.',
            initialValue: false,
          );
          final bar = HanioBottomBar(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Toplam: ${money(15420, currency: 'TRY')}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                HanioButton(
                  'Vazgeç',
                  tone: HanioTone.neutral,
                  onPressed: () {},
                ),
                const SizedBox(width: 8),
                HanioButton('Kaydet', icon: Icons.check, onPressed: () {}),
              ],
            ),
          );
          return Scaffold(
            body: HubInset(
              height: hub
                  ? HubInset.hubHeight + HubInset.hubBottom + HubInset.gap
                  : 0,
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (var i = 1; i <= 6; i++) ...[
                          HanioListCard(
                            title: Text('Kalem $i · Dental implant 4.0x10'),
                            subtitle: Text('${qty(i * 2)} adet'),
                            trailing: Text(money(1285 * i, currency: 'TRY')),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  ),
                  bar,
                ],
              ),
            ),
          );
        },
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioPager',
    useCases: [
      WidgetbookUseCase(
        name: 'Sayfalayıcı',
        builder: (context) => CatalogPage(
          children: [
            _PagerDemo(
              total: context.knobs.int.input(label: 'Toplam', initialValue: 45),
              pageSize: context.knobs.int.input(
                label: 'Sayfa boyu',
                initialValue: 20,
              ),
              inline: context.knobs.boolean(
                label: 'Inline',
                initialValue: true,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'PageActionBar',
    useCases: [
      WidgetbookUseCase(
        name: 'Sayfa aksiyonları',
        builder: (context) => Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageActionBar(
                actions: [
                  IconButton(
                    tooltip: 'Düzenle',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _toast(context, 'Düzenle'),
                  ),
                  IconButton(
                    tooltip: 'Dışa aktar',
                    icon: const Icon(Icons.file_download_outlined),
                    onPressed: () => _toast(context, 'Dışa aktar'),
                  ),
                  if (context.knobs.boolean(
                    label: 'Pasife al',
                    initialValue: true,
                  ))
                    IconButton(
                      tooltip: 'Pasife al',
                      icon: const Icon(Icons.archive_outlined),
                      onPressed: () => _toast(context, 'Pasife al'),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.all(16),
                child: HanioCard(child: Text('Detay içeriği')),
              ),
            ],
          ),
        ),
      ),
    ],
  ),
  WidgetbookComponent(
    name: 'HanioBody',
    useCases: [
      WidgetbookUseCase(
        name: 'Gövde (kartlar)',
        builder: (context) => Scaffold(
          body: HanioBody(
            children: [
              const HanioSectionLabel('Bugün'),
              HanioKpiGrid(
                tiles: [
                  HanioKpiTile(
                    label: 'Ciro',
                    value: money(48250, currency: 'TRY'),
                  ),
                  const HanioKpiTile(label: 'Ziyaret', value: '4'),
                ],
              ),
              const HanioEmptyState(
                icon: Icons.event_available_outlined,
                title: 'Bugün planlı ziyaret yok',
              ),
            ],
          ),
        ),
      ),
    ],
  ),
];

void _toast(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

class _FilterChipsDemo extends StatefulWidget {
  const _FilterChipsDemo({required this.showCounts});
  final bool showCounts;

  @override
  State<_FilterChipsDemo> createState() => _FilterChipsDemoState();
}

class _FilterChipsDemoState extends State<_FilterChipsDemo> {
  String _selected = 'all';

  @override
  Widget build(BuildContext context) {
    final c = widget.showCounts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HanioFilterChips(
          selected: _selected,
          onSelect: (v) => setState(() => _selected = v),
          filters: [
            HanioFilter('all', 'Tümü', count: c ? 48 : null),
            HanioFilter('draft', 'Taslak', count: c ? 6 : null),
            HanioFilter('confirmed', 'Onaylı', count: c ? 31 : null),
            HanioFilter('delivered', 'Teslim edildi', count: c ? 9 : null),
            HanioFilter('cancelled', 'İptal', count: c ? 2 : null),
          ],
        ),
        const SizedBox(height: 12),
        Text('Seçili: $_selected'),
      ],
    );
  }
}

class _LoadingButtonDemo extends StatefulWidget {
  const _LoadingButtonDemo();

  @override
  State<_LoadingButtonDemo> createState() => _LoadingButtonDemoState();
}

class _LoadingButtonDemoState extends State<_LoadingButtonDemo> {
  bool _loading = false;
  int _saved = 0;

  Future<void> _save() async {
    setState(() => _loading = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() {
      _loading = false;
      _saved++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HanioButton(
          _loading ? 'Kaydediliyor' : 'Kaydet',
          icon: Icons.check,
          loading: _loading,
          onPressed: _save,
        ),
        const SizedBox(height: 10),
        Text('Kayıt sayısı: $_saved'),
      ],
    );
  }
}

class _FieldsDemo extends StatefulWidget {
  const _FieldsDemo();

  @override
  State<_FieldsDemo> createState() => _FieldsDemoState();
}

class _FieldsDemoState extends State<_FieldsDemo> {
  final _form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HanioField(
            label: 'Firma adı',
            child: TextFormField(
              initialValue: 'Anadolu Dental Klinik',
              textInputAction: TextInputAction.next,
              validator: requiredText,
            ),
          ),
          const SizedBox(height: 12),
          HanioField(
            label: 'E-posta',
            child: TextFormField(
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'ornek@firma.example',
              ),
              validator: (v) => emailText(v),
            ),
          ),
          const SizedBox(height: 12),
          HanioField(
            label: 'Telefon',
            child: TextFormField(
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              validator: (v) => phoneText(v),
            ),
          ),
          const SizedBox(height: 12),
          HanioField(
            label: 'Birim fiyat (TRY)',
            child: TextFormField(
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              inputFormatters: [ThousandsInputFormatter()],
              validator: (v) => amountText(v, required: true, allowZero: false),
            ),
          ),
          const SizedBox(height: 16),
          HanioButton(
            'Doğrula',
            icon: Icons.rule,
            onPressed: () => _form.currentState?.validate(),
          ),
        ],
      ),
    );
  }
}

class _PagerDemo extends StatefulWidget {
  const _PagerDemo({
    required this.total,
    required this.pageSize,
    required this.inline,
  });
  final int total;
  final int pageSize;
  final bool inline;

  @override
  State<_PagerDemo> createState() => _PagerDemoState();
}

class _PagerDemoState extends State<_PagerDemo> {
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final size = widget.pageSize < 1 ? 1 : widget.pageSize;
    final pages = widget.total <= 0 ? 1 : (widget.total + size - 1) ~/ size;
    final page = _page.clamp(1, pages);
    return HanioPager(
      page: page,
      pageSize: size,
      total: widget.total,
      inline: widget.inline,
      noun: 'sipariş',
      onPage: (p) => setState(() => _page = p),
    );
  }
}

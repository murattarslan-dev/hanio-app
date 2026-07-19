import 'package:flutter/material.dart';

class _Plan {
  const _Plan(this.key, this.name, this.price, this.color, this.features);
  final String key, name, price;
  final Color color;
  final List<String> features;
}

const _plans = [
  _Plan('free', 'Ücretsiz', '₺0/ay', Color(0xFF64748B),
      ['3 kullanıcı', '100 partner', '1 depo', 'Temel raporlar']),
  _Plan('basic', 'Başlangıç', '₺299/ay', Color(0xFF2563EB),
      ['7 kullanıcı', '1.000 partner', '3 depo', 'Tüm modüller']),
  _Plan('premium', 'Premium', '₺799/ay', Color(0xFF0F6E56),
      ['15 kullanıcı', 'Sınırsız partner', '5 depo', 'Öncelikli destek']),
  _Plan('enterprise', 'Kurumsal', 'Özel fiyat', Color(0xFF7C3AED),
      ['Sınırsız kullanıcı', 'Sınırsız her şey', 'Ayrı veritabanı', 'Özel entegrasyon']),
];

/// Plan secim kartlari. onSelect basariliysa null, hata mesaji doner.
class PlanCards extends StatefulWidget {
  const PlanCards({super.key, required this.current, required this.onSelect});

  final String current;
  final Future<String?> Function(String plan) onSelect;

  @override
  State<PlanCards> createState() => _PlanCardsState();
}

class _PlanCardsState extends State<PlanCards> {
  late String _current = widget.current;
  String? _busy;

  Future<void> _pick(String plan) async {
    if (plan == _current || _busy != null) return;
    setState(() => _busy = plan);
    final err = await widget.onSelect(plan);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (err == null) _current = plan;
    });
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plan güncellendi')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 560 ? 2 : 1;
      const sp = 12.0;
      final w = (c.maxWidth - sp * (cols - 1)) / cols;
      return Wrap(
        spacing: sp,
        runSpacing: sp,
        children: [for (final p in _plans) SizedBox(width: w, child: _card(p))],
      );
    });
  }

  Widget _card(_Plan p) {
    final scheme = Theme.of(context).colorScheme;
    final selected = p.key == _current;
    final busy = _busy == p.key;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _pick(p.key),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? p.color : scheme.outlineVariant, width: selected ? 2 : 1),
          color: selected ? p.color.withValues(alpha: 0.06) : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: p.color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const Spacer(),
            if (selected)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(20)),
                child: const Text('Mevcut', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
              )
            else if (busy)
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ]),
          const SizedBox(height: 6),
          Text(p.price, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.color)),
          const SizedBox(height: 10),
          for (final f in p.features)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(children: [
                Icon(Icons.check_circle, size: 15, color: p.color),
                const SizedBox(width: 7),
                Expanded(child: Text(f, style: const TextStyle(fontSize: 12.5))),
              ]),
            ),
        ]),
      ),
    );
  }
}

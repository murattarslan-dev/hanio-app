import 'package:material_ui/material_ui.dart';

/// AppBar artik shell'e ait (tek dis appbar). Sayfaya ozel aksiyonlar
/// (duzenle/sil, import-export, kisayollar) eskiden AppBar.actions icindeydi;
/// simdi govdenin ustunde saga yasli ince bir seritte gosteriliyor.
///
/// Bos liste verilirse hic yer kaplamaz.
class PageActionBar extends StatelessWidget {
  const PageActionBar({super.key, required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: actions,
      ),
    );
  }
}

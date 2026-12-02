import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:printing/printing.dart' show PdfPreview;

import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../../core/widgets/page_action_bar.dart';
import '../../../l10n/l10n.dart';
import '../data/pdf_template.dart';
import '../data/template_repository.dart';
import '../logic/template_cubit.dart';
import 'demo_document.dart';
import 'pdf_renderer.dart';

/// Sirketin teklif/ozet PDF'inin duzenini ayarlayan ekran.
/// Kabuk kurallari: kendi AppBar'ini KOYMAZ, renkleri paletten alir,
/// govde [HanioBody] ile dogru alt bosluga sahiptir.
class TemplateEditorPage extends StatelessWidget {
  const TemplateEditorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TemplateCubit(TemplateRepository())..load(),
      child: const _TemplateEditorView(),
    );
  }
}

class _TemplateEditorView extends StatefulWidget {
  const _TemplateEditorView();

  @override
  State<_TemplateEditorView> createState() => _TemplateEditorViewState();
}

class _TemplateEditorViewState extends State<_TemplateEditorView> {
  static const _swatches = <String>[
    '#0F766E', // teal (varsayilan)
    '#1D4ED8', // mavi
    '#0F172A', // lacivert
    '#B45309', // amber
    '#B91C1C', // kirmizi
    '#4D7C0F', // yesil
    '#6D28D9', // mor
    '#374151', // gri
  ];

  final _controllers = <String, TextEditingController>{};
  Timer? _debounce;
  DocKind _previewKind = DocKind.draft;
  String _pane = 'edit'; // dar ekranda: edit | preview
  String? _hexError; // gecersiz renk kodu (alan altinda)

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(String key, String initial) {
    final existing = _controllers[key];
    if (existing != null) return existing;
    final c = TextEditingController(text: initial);
    _controllers[key] = c;
    return c;
  }

  /// Sunucudan taze sablon geldiginde (yukleme / varsayilana donus) alanlari tazeler.
  void _syncControllers(PdfTemplate tpl) {
    void set(String key, String value) {
      final c = _controllers[key];
      if (c != null && c.text != value) c.text = value;
    }

    set('accent', tpl.accentHex);
    for (final k in DocKind.values) {
      set('title_${k.key}', tpl.titles[k.key] ?? '');
    }
    set('terms', tpl.section(SectionKeys.terms).text);
    set('footer', tpl.footer.text);
  }

  void _debounced(void Function() apply) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), apply);
  }

  TemplateCubit get _cubit => context.read<TemplateCubit>();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TemplateCubit, TemplateState>(
      listenWhen: (a, b) => a.savedAt != b.savedAt || (a.loading && !b.loading),
      listener: (context, state) {
        final tpl = state.tpl;
        if (tpl != null && !state.dirty) _syncControllers(tpl);
        if (state.savedAt != null && !state.saving && state.error == null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
                SnackBar(content: Text(context.l10n.documentsTemplateSaved)));
        }
      },
      builder: (context, state) {
        Widget body;
        if (state.loading) {
          body = const Center(child: CircularProgressIndicator());
        } else if (state.tpl == null) {
          body = HanioError(message: state.error, onRetry: _cubit.load);
        } else {
          body = isWide(context) ? _wide(state) : _narrow(state);
        }
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: UnsavedChangesGuard(
            dirty: state.dirty,
            child: Column(children: [
              _actions(state),
              Expanded(child: body),
            ]),
          ),
        );
      },
    );
  }

  // --------------------------------------------------------------- aksiyonlar

  Widget _actions(TemplateState state) {
    final p = context.palette;
    if (state.loading || state.tpl == null) return const SizedBox.shrink();
    return PageActionBar(actions: [
      if (state.dirty)
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text(context.l10n.documentsTemplateUnsaved,
              style: context.type.label
                  .copyWith(color: p.ink3, fontWeight: FontWeight.w400)),
        ),
      TextButton(
        onPressed: state.saving ? null : _confirmReset,
        child: Text(context.l10n.documentsTemplateReset),
      ),
      const SizedBox(width: 6),
      HanioButton(
        context.l10n.commonSave,
        icon: Icons.save_outlined,
        loading: state.saving,
        onPressed: state.dirty ? _cubit.save : null,
      ),
    ]);
  }

  Future<void> _confirmReset() async {
    final ok = await confirmAction(context,
        title: context.l10n.documentsTemplateResetTitle,
        message: context.l10n.documentsTemplateResetMessage,
        confirmLabel: context.l10n.documentsTemplateReset);
    if (ok) await _cubit.resetToDefaults();
  }

  // ------------------------------------------------------------------ yerlesim

  Widget _wide(TemplateState state) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _editor(state)),
          Container(width: 1, color: context.palette.line2),
          SizedBox(width: 460, child: _preview(state)),
        ],
      );

  Widget _narrow(TemplateState state) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                  value: 'edit',
                  label: Text(context.l10n.documentsTemplatePaneEdit),
                  icon: const Icon(Icons.tune, size: 18)),
              ButtonSegment(
                  value: 'preview',
                  label: Text(context.l10n.documentsTemplatePanePreview),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18)),
            ],
            selected: {_pane},
            onSelectionChanged: (v) => setState(() => _pane = v.first),
          ),
        ),
        Expanded(child: _pane == 'edit' ? _editor(state) : _preview(state)),
      ]);

  // ------------------------------------------------------------------ onizleme

  Widget _preview(TemplateState state) {
    final tpl = state.tpl!;
    // Sablon veya belge tipi degisince PdfPreview'i bastan kur.
    final sig = '${jsonEncode(tpl.toJson())}|${_previewKind.key}';
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: SegmentedButton<DocKind>(
          showSelectedIcon: false,
          segments: DocKind.values
              .map((k) =>
                  ButtonSegment<DocKind>(value: k, label: Text(k.screenTitle)))
              .toList(),
          selected: {_previewKind},
          onSelectionChanged: (v) => setState(() => _previewKind = v.first),
        ),
      ),
      Expanded(
        child: PdfPreview(
          key: ValueKey(sig),
          build: (_) => renderDocumentPdf(
            tpl: tpl,
            data: demoDocumentData(state.company, _previewKind),
          ),
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          allowPrinting: false,
          allowSharing: false,
          loadingWidget: const Center(child: CircularProgressIndicator()),
        ),
      ),
    ]);
  }

  // -------------------------------------------------------------------- editor

  Widget _editor(TemplateState state) {
    final tpl = state.tpl!;
    return HanioBody(children: [
      if (state.error != null) _errorBanner(state.error!),
      _generalCard(tpl),
      _titlesCard(tpl),
      _headerCard(tpl),
      _sectionsCard(tpl),
      _footerCard(tpl),
    ]);
  }

  Widget _errorBanner(String msg) {
    final p = context.palette;
    return HanioCard(
      color: p.dangerBg,
      child: Row(children: [
        Icon(Icons.error_outline, color: p.danger, size: 20),
        const SizedBox(width: 10),
        Expanded(
            child: Text(msg,
                style: context.type.bodySm.copyWith(color: p.danger))),
      ]),
    );
  }

  // ---- genel: renk + kagit ----
  Widget _generalCard(PdfTemplate tpl) {
    final l = context.l10n;
    return HanioSectionCard(
      label: l.documentsTemplateGeneral,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        HanioField(
          label: l.documentsTemplateBrandColor,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final hex in _swatches) _swatch(hex, tpl.accentHex),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: 160,
              child: TextField(
                controller: _ctrl('accent', tpl.accentHex),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '#0F766E',
                  errorText: _hexError,
                  errorMaxLines: 2,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) {
                  final normalized = v.startsWith('#') ? v : '#$v';
                  final bad = hexToArgb(normalized) == null;
                  // Gecersiz kod sessizce yok sayilmasin: alan altinda uyari.
                  setState(() => _hexError =
                      bad ? l.documentsTemplateBrandColorInvalid : null);
                  if (bad) return;
                  _debounced(
                      () => _cubit.update(tpl.copyWith(accentHex: normalized)));
                },
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        HanioField(
          label: l.documentsTemplatePaperSize,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<PaperSize>(
              showSelectedIcon: false,
              segments: PaperSize.values
                  .map((e) =>
                      ButtonSegment<PaperSize>(value: e, label: Text(e.label)))
                  .toList(),
              selected: {tpl.paper},
              onSelectionChanged: (v) =>
                  _cubit.update(tpl.copyWith(paper: v.first)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(l.documentsTemplateCompanyInfoNote, style: context.type.caption),
      ]),
    );
  }

  Widget _swatch(String hex, String selectedHex) {
    final argb = hexToArgb(hex) ?? 0xFF0F766E;
    final selected = hex.toUpperCase() == selectedHex.toUpperCase();
    // Renk kutusu: ekran okuyucuda kod + secili bilgisi, 44 dp hedef.
    return Semantics(
      button: true,
      selected: selected,
      label: context.l10n.documentsTemplateBrandColorSemantics(hex),
      child: Tooltip(
        message: hex,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () {
            final c = _controllers['accent'];
            if (c != null) c.text = hex;
            setState(() => _hexError = null);
            final tpl = _cubit.state.tpl;
            if (tpl != null) _cubit.update(tpl.copyWith(accentHex: hex));
          },
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Color(argb),
                borderRadius: BorderRadius.circular(9),
                border: selected
                    ? Border.all(color: context.palette.onSurface, width: 2.5)
                    : Border.all(color: context.palette.line),
              ),
              // Paletteki tum hazir renkler koyu: onay isareti beyaz (onPrimary).
              child: selected
                  ? Icon(Icons.check,
                      size: 16, color: context.palette.onPrimary)
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  // ---- belge basliklari ----
  Widget _titlesCard(PdfTemplate tpl) {
    final p = context.palette;
    return HanioSectionCard(
      label: context.l10n.documentsTemplateTitles,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.l10n.documentsTemplateTitlesHelp,
            style: context.type.label
                .copyWith(color: p.ink3, fontWeight: FontWeight.w400)),
        const SizedBox(height: 12),
        for (final k in DocKind.values) ...[
          HanioField(
            label: k.screenTitle,
            child: TextField(
              controller: _ctrl('title_${k.key}', tpl.titles[k.key] ?? ''),
              decoration: InputDecoration(
                isDense: true,
                hintText: k.defaultTitle,
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => _debounced(() {
                final next = Map<String, String>.from(tpl.titles);
                if (v.trim().isEmpty) {
                  next.remove(k.key);
                } else {
                  next[k.key] = v.trim();
                }
                _cubit.update(tpl.copyWith(titles: next));
              }),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ]),
    );
  }

  // ---- antet ----
  Widget _headerCard(PdfTemplate tpl) {
    final h = tpl.header;
    void set(HeaderConfig next) => _cubit.update(tpl.copyWith(header: next));
    final l = context.l10n;
    return HanioSectionCard(
      label: l.documentsTemplateHeader,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        HanioField(
          label: l.documentsTemplateLogo,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<LogoPos>(
              showSelectedIcon: false,
              segments: LogoPos.values
                  .map((e) =>
                      ButtonSegment<LogoPos>(value: e, label: Text(e.label)))
                  .toList(),
              selected: {h.logo},
              onSelectionChanged: (v) => set(h.copyWith(logo: v.first)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        _switch(l.documentsTemplateShowLegalName, h.showLegalName,
            (v) => set(h.copyWith(showLegalName: v))),
        _switch(l.documentsTemplateShowTaxInfo, h.showTaxInfo,
            (v) => set(h.copyWith(showTaxInfo: v))),
        _switch(l.documentsTemplateShowAddress, h.showAddress,
            (v) => set(h.copyWith(showAddress: v))),
        _switch(l.documentsTemplateShowContact, h.showContact,
            (v) => set(h.copyWith(showContact: v))),
        _switch(l.documentsTemplateShowCode, h.showCode,
            (v) => set(h.copyWith(showCode: v))),
        _switch(l.documentsTemplateShowDate, h.showDate,
            (v) => set(h.copyWith(showDate: v)),
            last: true),
      ]),
    );
  }

  // ---- bolumler ----
  Widget _sectionsCard(PdfTemplate tpl) {
    final p = context.palette;
    final rows = <Widget>[];
    for (var i = 0; i < tpl.sections.length; i++) {
      rows.add(_sectionRow(tpl, i));
    }
    return HanioSectionCard(
      label: context.l10n.documentsTemplateSections,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.l10n.documentsTemplateSectionsHelp,
            style: context.type.label
                .copyWith(color: p.ink3, fontWeight: FontWeight.w400)),
        const SizedBox(height: 6),
        ...rows,
      ]),
    );
  }

  Widget _sectionRow(PdfTemplate tpl, int index) {
    final p = context.palette;
    final sec = tpl.sections[index];
    final last = index == tpl.sections.length - 1;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.line)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Column(children: [
            _iconBtn(
                Icons.keyboard_arrow_up,
                context.l10n.documentsTemplateMoveUp,
                index == 0
                    ? null
                    : () => _cubit.update(tpl.movedSection(index, index - 1))),
            _iconBtn(
                Icons.keyboard_arrow_down,
                context.l10n.documentsTemplateMoveDown,
                last
                    ? null
                    : () => _cubit.update(tpl.movedSection(index, index + 1))),
          ]),
          const SizedBox(width: 8),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(SectionKeys.labels[sec.key] ?? sec.key,
                  style:
                      context.type.body.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(SectionKeys.hints[sec.key] ?? '',
                  style: context.type.caption),
            ]),
          ),
          Switch(
            value: sec.visible,
            onChanged: (v) =>
                _cubit.update(tpl.withSection(sec.copyWith(visible: v))),
          ),
        ]),
        if (sec.visible && sec.key == SectionKeys.items) _itemColumns(tpl, sec),
        if (sec.visible && sec.key == SectionKeys.totals) _totalRows(tpl, sec),
        if (sec.visible && sec.key == SectionKeys.terms) _termsField(tpl, sec),
      ]),
    );
  }

  Widget _iconBtn(IconData icon, String tooltip, VoidCallback? onTap) {
    final p = context.palette;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      padding: EdgeInsets.zero,
      icon: Icon(icon, size: 22, color: onTap == null ? p.line2 : p.ink2),
    );
  }

  Widget _itemColumns(PdfTemplate tpl, SectionConfig sec) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final c in ItemColumns.all)
            _toggleChip(
              label: ItemColumns.shortLabels[c] ?? c,
              on: sec.columns.contains(c),
              locked: ItemColumns.mandatory.contains(c),
              onTap: () {
                final next = List<String>.from(sec.columns);
                if (next.contains(c)) {
                  next.remove(c);
                } else {
                  next.add(c);
                }
                next.sort((a, b) => ItemColumns.all
                    .indexOf(a)
                    .compareTo(ItemColumns.all.indexOf(b)));
                _cubit.update(tpl.withSection(sec.copyWith(columns: next)));
              },
            ),
        ],
      ),
    );
  }

  Widget _totalRows(PdfTemplate tpl, SectionConfig sec) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final r in TotalRows.all)
              _toggleChip(
                label: TotalRows.labels[r] ?? r,
                on: sec.rows.contains(r),
                locked: TotalRows.mandatory.contains(r),
                onTap: () {
                  final next = List<String>.from(sec.rows);
                  if (next.contains(r)) {
                    next.remove(r);
                  } else {
                    next.add(r);
                  }
                  next.sort((a, b) => TotalRows.all
                      .indexOf(a)
                      .compareTo(TotalRows.all.indexOf(b)));
                  _cubit.update(tpl.withSection(sec.copyWith(rows: next)));
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(context.l10n.documentsTemplateTryEquivalentNote,
            style: context.type.caption),
      ]),
    );
  }

  Widget _termsField(PdfTemplate tpl, SectionConfig sec) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, top: 8),
      child: TextField(
        controller: _ctrl('terms', sec.text),
        minLines: 2,
        maxLines: 6,
        decoration: InputDecoration(
          isDense: true,
          hintText: context.l10n.documentsTemplateTermsHint,
          border: const OutlineInputBorder(),
        ),
        onChanged: (v) => _debounced(
            () => _cubit.update(tpl.withSection(sec.copyWith(text: v)))),
      ),
    );
  }

  // ---- alt bilgi ----
  Widget _footerCard(PdfTemplate tpl) {
    final f = tpl.footer;
    final l = context.l10n;
    return HanioSectionCard(
      label: l.documentsTemplateFooter,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        HanioField(
          label: l.documentsTemplateFooterText,
          child: TextField(
            controller: _ctrl('footer', f.text),
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              isDense: true,
              hintText: l.documentsTemplateFooterHint,
              border: const OutlineInputBorder(),
            ),
            onChanged: (v) => _debounced(
                () => _cubit.update(tpl.copyWith(footer: f.copyWith(text: v)))),
          ),
        ),
        const SizedBox(height: 6),
        _switch(
            l.documentsTemplatePageNumbers,
            f.showPageNumbers,
            (v) => _cubit
                .update(tpl.copyWith(footer: f.copyWith(showPageNumbers: v))),
            last: true),
      ]),
    );
  }

  // ---- ortak parcalar ----

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged,
      {bool last = false}) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(children: [
        Expanded(
          child: Text(label, style: context.type.body),
        ),
        Switch(value: value, onChanged: onChanged),
      ]),
    );
  }

  Widget _toggleChip({
    required String label,
    required bool on,
    required bool locked,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    final bg = on ? p.primaryTint : p.surfaceAlt;
    final fg = on ? p.primary : p.ink3;
    return Semantics(
      button: true,
      selected: on,
      enabled: !locked,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: locked ? null : onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? p.primary : p.line),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(locked ? Icons.lock_outline : (on ? Icons.check : Icons.add),
                  size: 14, color: fg),
              const SizedBox(width: 5),
              Text(label,
                  style: context.type.label
                      .copyWith(fontWeight: FontWeight.w600, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart' show trUpper;
import '../../../l10n/l10n.dart';
import '../data/signing_repository.dart';

/// KVKK aydinlatma metnini alt sayfada gosterir (imza sayfasindaki baglanti).
/// [load] `{company_name, text}` doner.
Future<void> showPrivacyNoticeSheet(
    BuildContext context, Future<Map<String, dynamic>> Function() load) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.85,
      child: _NoticeLoader(
          load: load, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24)),
    ),
  );
}

/// Herkese acik sayfa: `<web>/kvkk/<sirket-id>` (imza maili ve teklif PDF'indeki
/// baglanti). Kabuk ve giris yonlendirmesinin DISINDA, oturum gerektirmez.
class PublicPrivacyNoticePage extends StatelessWidget {
  const PublicPrivacyNoticePage({super.key, required this.companyId});

  final String companyId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _NoticeLoader(
              load: () => SigningRepository().companyNotice(companyId),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
              card: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _NoticeLoader extends StatefulWidget {
  const _NoticeLoader(
      {required this.load, required this.padding, this.card = false});

  final Future<Map<String, dynamic>> Function() load;
  final EdgeInsets padding;
  final bool card;

  @override
  State<_NoticeLoader> createState() => _NoticeLoaderState();
}

class _NoticeLoaderState extends State<_NoticeLoader> {
  late Future<Map<String, dynamic>> _future = widget.load();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: widget.padding,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(apiErrorMessage(snap.error!),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.ink2)),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() => _future = widget.load()),
                  child: Text(context.l10n.commonRetry),
                ),
              ]),
            ),
          );
        }
        final d = snap.data ?? const {};
        final company = (d['company_name'] ?? '').toString();
        final body =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (company.isNotEmpty)
            Text(trUpper(company),
                style: context.type.caption
                    .copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.1)),
          const SizedBox(height: 4),
          Text(context.l10n.signingNoticeTitle, style: context.type.subtitle),
          const SizedBox(height: 10),
          SelectableText((d['text'] ?? '').toString(),
              style: context.type.bodySm
                  .copyWith(height: 1.55, color: p.onSurface)),
        ]);
        return SingleChildScrollView(
          padding: widget.padding,
          child: widget.card
              ? Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.line),
                  ),
                  child: body,
                )
              : body,
        );
      },
    );
  }
}

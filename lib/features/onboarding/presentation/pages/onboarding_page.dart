import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_logo.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../dashboard/dashboard_module.dart';
import '../../logic/onboarding_cubit.dart';
import '../widgets/onboarding_slide_view.dart';
import '../widgets/onboarding_slides.dart';
import '../../../../l10n/l10n.dart';

/// Onboarding: kabuk DISINDA yasar (appbar/hub yok). Ust satirda marka +
/// "Atla", ortada kaydirilabilir slaytlar, altta nokta gostergesi + Geri/İleri.
/// Zemin saydam: uygulamanin kagit dokusu arkada gorunur.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;

  static const _kDuration = Duration(milliseconds: 380);
  static const _kCurve = Curves.easeOutCubic;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLast => _page == onboardingSlides(context.l10n).length - 1;

  void _next() {
    if (_isLast) return _complete();
    _controller.nextPage(duration: _kDuration, curve: _kCurve);
  }

  void _prev() =>
      _controller.previousPage(duration: _kDuration, curve: _kCurve);

  void _complete() => context.read<OnboardingCubit>().markAsComplete();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final wide = isWide(context);
    return BlocListener<OnboardingCubit, OnboardingState>(
      listener: (context, state) {
        if (state is OnboardingCompleted) context.goHome();
        if (state is OnboardingError) {
          // Kayit basarisiz olsa da kullanici takilmaz: uygulamaya devam
          // edilir (oturum yoksa yonlendirme girise goturur). Mesaj kok messenger'da kalir ve
          // "Tekrar dene" kaydi yeniden dener.
          final cubit = context.read<OnboardingCubit>();
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text(state.message),
              duration: const Duration(seconds: 8),
              action: SnackBarAction(
                  label: context.l10n.commonRetry,
                  onPressed: cubit.markAsComplete),
            ));
          context.goHome();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(children: [
                _Header(onSkip: _isLast ? null : _complete, wide: wide),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: onboardingSlides(context.l10n).length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => OnboardingSlideView(
                        slide: onboardingSlides(context.l10n)[i], wide: wide),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      wide ? 48 : 20, 8, wide ? 48 : 20, wide ? 20 : 12),
                  child: Row(children: [
                    _Dots(
                        count: onboardingSlides(context.l10n).length,
                        index: _page,
                        color: p.primary,
                        muted: p.line2),
                    const Spacer(),
                    if (_page > 0) ...[
                      HanioButton(context.l10n.onboardingBack,
                          icon: Icons.arrow_back_rounded,
                          tone: HanioTone.neutral,
                          onPressed: _prev),
                      const SizedBox(width: 10),
                    ],
                    HanioButton(
                      _isLast
                          ? context.l10n.onboardingStart
                          : context.l10n.onboardingNext,
                      icon: _isLast
                          ? Icons.rocket_launch_outlined
                          : Icons.arrow_forward_rounded,
                      onPressed: _next,
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSkip, required this.wide});

  final VoidCallback? onSkip;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          wide ? 48 : 20, wide ? 22 : 12, wide ? 40 : 12, 4),
      child: Row(children: [
        const HanioLogo(size: 30),
        const SizedBox(width: 10),
        Text('Hanio', style: context.type.kpi.copyWith(letterSpacing: -.4)),
        const Spacer(),
        AnimatedOpacity(
          opacity: onSkip == null ? 0 : 1,
          duration: const Duration(milliseconds: 200),
          child: TextButton(
            onPressed: onSkip,
            child: Text(context.l10n.onboardingSkip,
                style: TextStyle(fontWeight: FontWeight.w700, color: p.ink2)),
          ),
        ),
      ]),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots(
      {required this.count,
      required this.index,
      required this.color,
      required this.muted});

  final int count;
  final int index;
  final Color color;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.only(right: 6),
          width: i == index ? 22 : 8,
          height: 8,
          decoration: BoxDecoration(
              color: i == index ? color : muted,
              borderRadius: BorderRadius.circular(999)),
        ),
    ]);
  }
}

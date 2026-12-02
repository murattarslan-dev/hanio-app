import 'package:material_ui/material_ui.dart';
import 'package:hanio_app/core/theme/app_theme.dart';

/// Uygulamanin `MaterialApp.builder`'indaki zemini taklit eder: palet zemini +
/// saman kagidi dokusu (koyu temada `hay_dark`). Doku ana paketin asset'idir,
/// `package: 'hanio_app'` ile okunur.
///
/// Ayrica use case'i kendi [Navigator]'una koyar: `showDialog`, `Navigator.push`
/// ve `UnsavedChangesGuard` secili viewport/tema/yazi olcegi icinde calisir.
/// (`useRootNavigator: true` kullanan alt sayfalar, orn. partner secici ve imza
/// paneli, Widgetbook'un kok navigator'unda, yani viewport'un disinda acilir.)
class CatalogFrame extends StatelessWidget {
  const CatalogFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background,
        image: DecorationImage(
          image: AssetImage(
            isDark ? 'assets/textures/hay_dark.png' : 'assets/textures/hay.png',
            package: 'hanio_app',
          ),
          repeat: ImageRepeat.repeat,
        ),
      ),
      child: _CurrentUseCase(
        useCase: child,
        child: Navigator(
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (context) => _CurrentUseCase.of(context),
          ),
        ),
      ),
    );
  }
}

/// Ic Navigator'in ilk sayfasi, knob/addon degisince guncel use case'i
/// buradan okur (rota builder'i ilk use case'i yakalayip eskimesin diye).
class _CurrentUseCase extends InheritedWidget {
  const _CurrentUseCase({required this.useCase, required super.child});

  final Widget useCase;

  static Widget of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CurrentUseCase>()!.useCase;

  @override
  bool updateShouldNotify(_CurrentUseCase oldWidget) =>
      !identical(oldWidget.useCase, useCase);
}

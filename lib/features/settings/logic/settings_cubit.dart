import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  const SettingsState({required this.themeMode, required this.lang});
  final ThemeMode themeMode;
  final String lang; // 'tr' | 'en'

  SettingsState copyWith({ThemeMode? themeMode, String? lang}) => SettingsState(
      themeMode: themeMode ?? this.themeMode, lang: lang ?? this.lang);
}

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(this._prefs) : super(_load(_prefs));

  final SharedPreferences _prefs;

  static SettingsState _load(SharedPreferences p) {
    final t = p.getString('theme_mode') ?? 'system';
    final l = p.getString('lang') ?? 'tr';
    return SettingsState(themeMode: _parse(t), lang: l);
  }

  static ThemeMode _parse(String s) => switch (s) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  void setThemeMode(ThemeMode m) {
    _prefs.setString('theme_mode', m.name);
    emit(state.copyWith(themeMode: m));
  }

  void setLang(String lang) {
    _prefs.setString('lang', lang);
    emit(state.copyWith(lang: lang));
  }
}

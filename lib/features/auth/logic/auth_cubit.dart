import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/auth_repository.dart';
import '../data/models/user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState extends Equatable {
  const AuthState({this.status = AuthStatus.unknown, this.user, this.error});

  final AuthStatus status;
  final User? user;

  /// Oturum kontrolu ag hatasiyla bittiyse mesaj (durum `unknown` kalir,
  /// acilis ekrani "Tekrar dene" gosterir).
  final String? error;

  @override
  List<Object?> get props => [status, user, error];
}

/// Oturum durumu — GoRouter yonlendirmesi bunu dinler.
class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repo) : super(const AuthState());

  final AuthRepository _repo;

  Future<void> check() async {
    // Tekrar denemede hata kalkar, acilis ekrani yeniden yukleniyor gosterir.
    if (state.error != null) emit(const AuthState());
    final User? user;
    try {
      user = await _repo.me();
    } catch (e) {
      // Oturum acikken (profil yenileme) ag hatasi oturumu bozmaz.
      if (state.status == AuthStatus.authenticated) return;
      emit(AuthState(error: apiErrorMessage(e)));
      return;
    }
    emit(user != null
        ? AuthState(status: AuthStatus.authenticated, user: user)
        : const AuthState(status: AuthStatus.unauthenticated));
  }

  void onAuthenticated(User user) =>
      emit(AuthState(status: AuthStatus.authenticated, user: user));

  /// Varsayilan yalniz bu cihazdan cikar; [allDevices] tum oturumlari kapatir.
  /// Durum unauthenticated olunca main.dart PushService.onLoggedOut'u cagirir.
  Future<void> logout({bool allDevices = false}) async {
    await _repo.logout(allDevices: allDevices);
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }

  /// DioClient refresh basarisiz olunca cagirir.
  void sessionExpired() =>
      emit(const AuthState(status: AuthStatus.unauthenticated));
}

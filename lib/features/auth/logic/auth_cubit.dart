import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../data/auth_repository.dart';
import '../data/models/user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState extends Equatable {
  const AuthState({this.status = AuthStatus.unknown, this.user});

  final AuthStatus status;
  final User? user;

  @override
  List<Object?> get props => [status, user];
}

/// Oturum durumu — GoRouter yonlendirmesi bunu dinler.
class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repo) : super(const AuthState());

  final AuthRepository _repo;

  Future<void> check() async {
    final user = await _repo.me();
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

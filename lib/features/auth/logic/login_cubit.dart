import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../data/auth_repository.dart';

enum LoginStatus { idle, loading, otpSent, error }

class LoginState extends Equatable {
  const LoginState(
      {this.status = LoginStatus.idle, this.email = '', this.error});

  final LoginStatus status;
  final String email;
  final String? error;

  @override
  List<Object?> get props => [status, email, error];
}

/// Giris (email -> OTP) ve sirket kayit formlari.
class LoginCubit extends Cubit<LoginState> {
  LoginCubit(this._repo) : super(const LoginState());

  final AuthRepository _repo;

  Future<void> requestOtp(String email) async {
    emit(LoginState(status: LoginStatus.loading, email: email));
    try {
      await _repo.requestOtp(email);
      emit(LoginState(status: LoginStatus.otpSent, email: email));
    } catch (e) {
      emit(LoginState(
          status: LoginStatus.error,
          email: email,
          error: _repo.errorMessage(e)));
    }
  }

  Future<void> register({
    required String companyName,
    required String ownerName,
    required String email,
  }) async {
    emit(LoginState(status: LoginStatus.loading, email: email));
    try {
      await _repo.registerCompany(
          companyName: companyName, ownerName: ownerName, email: email);
      emit(LoginState(status: LoginStatus.otpSent, email: email));
    } catch (e) {
      emit(LoginState(
          status: LoginStatus.error,
          email: email,
          error: _repo.errorMessage(e)));
    }
  }
}

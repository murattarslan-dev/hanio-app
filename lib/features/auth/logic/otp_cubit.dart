import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../data/auth_repository.dart';
import '../data/models/user.dart';

enum OtpStatus { idle, loading, success, error }

class OtpState extends Equatable {
  const OtpState({this.status = OtpStatus.idle, this.user, this.error});

  final OtpStatus status;
  final User? user;
  final String? error;

  @override
  List<Object?> get props => [status, user, error];
}

class OtpCubit extends Cubit<OtpState> {
  OtpCubit(this._repo) : super(const OtpState());

  final AuthRepository _repo;

  Future<void> verify({required String email, required String code}) async {
    emit(const OtpState(status: OtpStatus.loading));
    try {
      final user = await _repo.verifyOtp(email: email, code: code);
      emit(OtpState(status: OtpStatus.success, user: user));
    } catch (e) {
      emit(OtpState(status: OtpStatus.error, error: _repo.errorMessage(e)));
    }
  }
}

import 'package:equatable/equatable.dart';

class User extends Equatable {
  const User({
    required this.id,
    required this.companyId,
    required this.email,
    required this.name,
    required this.role,
    this.assistantEnabled,
  });

  final String id;
  final String companyId;
  final String email;
  final String name;
  final String role;

  /// Asistan bu sirkete acik mi (`company.assistant_enabled`, yalniz
  /// `/auth/me`). null: henuz okunmadi (kodla yeni giris); kapali sayilir.
  final bool? assistantEnabled;

  factory User.fromJson(Map<String, dynamic> j, {bool? assistantEnabled}) =>
      User(
        id: j['id'] as String? ?? '',
        companyId: j['company_id'] as String? ?? '',
        email: j['email'] as String? ?? '',
        name: j['name'] as String? ?? '',
        role: j['role'] as String? ?? '',
        assistantEnabled: assistantEnabled,
      );

  @override
  List<Object?> get props =>
      [id, companyId, email, name, role, assistantEnabled];
}

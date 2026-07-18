import 'package:equatable/equatable.dart';

class User extends Equatable {
  const User({
    required this.id,
    required this.companyId,
    required this.email,
    required this.name,
    required this.role,
  });

  final String id;
  final String companyId;
  final String email;
  final String name;
  final String role;

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'] as String? ?? '',
        companyId: j['company_id'] as String? ?? '',
        email: j['email'] as String? ?? '',
        name: j['name'] as String? ?? '',
        role: j['role'] as String? ?? '',
      );

  @override
  List<Object?> get props => [id, companyId, email, name, role];
}

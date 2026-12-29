import '../firebase/firestore_collections.dart';

enum UserRole { owner, staff }

class User {
  final String id;
  final String name;
  final String username;
  final String password;
  final UserRole role;
  final String phone;
  final bool isActive;
  final String recoveryCode;

  const User({
    required this.id,
    required this.name,
    required this.username,
    required this.password,
    required this.role,
    this.phone = '',
    this.isActive = true,
    this.recoveryCode = '',
  });

  bool get isOwner => role == UserRole.owner;
  bool get isStaff => role == UserRole.staff;

  User copyWith({
    String? id,
    String? name,
    String? username,
    String? password,
    UserRole? role,
    String? phone,
    bool? isActive,
    String? recoveryCode,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      password: password ?? this.password,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      isActive: isActive ?? this.isActive,
      recoveryCode: recoveryCode ?? this.recoveryCode,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'username': username,
      'password': password,
      'role': role.name,
      'phone': phone,
      'isActive': isActive,
      'recoveryCode': recoveryCode,
    };
  }

  factory User.fromMap(Map<String, dynamic> map, {String? id}) {
    return User(
      id: id ?? map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      username: map['username']?.toString() ?? '',
      password: map['password']?.toString() ?? '',
      role: FirestoreParsers.parseEnum(
        UserRole.values,
        map['role'],
        UserRole.staff,
      ),
      phone: map['phone']?.toString() ?? '',
      isActive: FirestoreParsers.parseBool(map['isActive'], fallback: true),
      recoveryCode: map['recoveryCode']?.toString() ?? '',
    );
  }
}

class UserModel {
  final int? id;
  final String username;
  final String password;
  final String email;
  final String? photoUrl;
  final String role;

  UserModel({
    this.id,
    required this.username,
    required this.password,
    required this.email,
    this.photoUrl,
    required this.role,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'password': password,
      'email': email,
      'photo_url': photoUrl,
      'role': role,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      username: map['username'] as String,
      password: map['password'] as String,
      email: map['email'] as String,
      photoUrl: map['photo_url'] as String?,
      role: (map['role'] as String?) ?? 'pencari',
    );
  }

  UserModel copyWith({
    int? id,
    String? username,
    String? password,
    String? email,
    String? photoUrl,
    String? role,
  }) {
    return UserModel(
      id: id ?? this.id,
      username: username ?? this.username,
      password: password ?? this.password,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
    );
  }
}

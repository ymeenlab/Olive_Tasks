/// An account cached on this device. The plain password is never stored.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.salt,
    this.token,
  });

  final int id;
  final String name;
  final String email;
  final String passwordHash;
  final String salt;

  /// Null while the account has not yet been confirmed by the server.
  final String? token;

  factory AppUser.fromMap(Map<String, Object?> map) => AppUser(
        id: map['id'] as int,
        name: map['name'] as String,
        email: map['email'] as String,
        passwordHash: map['password_hash'] as String,
        salt: map['salt'] as String,
        token: map['token'] as String?,
      );
}

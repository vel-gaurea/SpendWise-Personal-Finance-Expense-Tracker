/// Local/authenticated user profile domain entity (never stores passwords).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.defaultCurrency,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String email;
  final String displayName;
  final String defaultCurrency;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserProfile copyWith({
    String? email,
    String? displayName,
    String? defaultCurrency,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Contract for reading and updating the local user profile.
abstract interface class UserRepository {
  Future<UserProfile?> getById(String userId);
  Stream<UserProfile?> watchById(String userId);
  Future<void> upsert(UserProfile profile);
}

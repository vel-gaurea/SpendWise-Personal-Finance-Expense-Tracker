import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/user_profile.dart';

/// Drift-backed implementation of [UserRepository].
class DriftUserRepository implements UserRepository {
  DriftUserRepository(this._db);

  final AppDatabase _db;

  @override
  Future<UserProfile?> getById(String userId) async {
    final row = await _db.userDao.getById(userId);
    return row == null ? null : _toDomain(row);
  }

  @override
  Stream<UserProfile?> watchById(String userId) {
    return _db.userDao
        .watchById(userId)
        .map((row) => row == null ? null : _toDomain(row));
  }

  @override
  Future<void> upsert(UserProfile profile) {
    return _db.userDao.upsert(
      UsersCompanion(
        id: Value(profile.id),
        email: Value(profile.email),
        displayName: Value(profile.displayName),
        defaultCurrency: Value(profile.defaultCurrency),
        createdAt: Value(profile.createdAt),
        updatedAt: Value(profile.updatedAt),
      ),
    );
  }

  UserProfile _toDomain(User row) {
    return UserProfile(
      id: row.id,
      email: row.email,
      displayName: row.displayName,
      defaultCurrency: row.defaultCurrency,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}

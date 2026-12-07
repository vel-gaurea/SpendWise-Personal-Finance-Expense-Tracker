import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/users_table.dart';

part 'user_dao.g.dart';

@DriftAccessor(tables: [Users])
class UserDao extends DatabaseAccessor<AppDatabase> with _$UserDaoMixin {
  UserDao(super.db);

  Future<User?> getById(String userId) {
    return (select(users)..where((t) => t.id.equals(userId))).getSingleOrNull();
  }

  Stream<User?> watchById(String userId) {
    return (select(
      users,
    )..where((t) => t.id.equals(userId))).watchSingleOrNull();
  }

  Future<void> upsert(UsersCompanion companion) {
    return into(users).insertOnConflictUpdate(companion);
  }
}

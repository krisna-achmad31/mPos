import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/firebase/collections.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/services/role_password.dart';

/// Password Owner / SPV per distributor: `distributors/{d}/settings/access`.
/// Dibaca sebelum masuk (layar pilih role), jadi memakai Firestore langsung, bukan TenantStore.
class RolePasswordRepository {
  RolePasswordRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String distributorId) => _db
      .collection(Collections.distributors)
      .doc(distributorId)
      .collection(Collections.settings)
      .doc('access');

  Future<RolePasswords> read(String distributorId) async =>
      RolePasswords.fromMap((await _doc(distributorId).get(const GetOptions(source: Source.server))).data());

  Stream<RolePasswords> watch(String distributorId) =>
      _doc(distributorId).snapshots().map((s) => RolePasswords.fromMap(s.data()));

  Future<void> save(String distributorId, UserRole role, String password) => _doc(distributorId).set({
        role.name: RolePassword.create(password).toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw const AppException('Password belum tersimpan. Cek koneksi internet lalu coba lagi.'),
      );
}

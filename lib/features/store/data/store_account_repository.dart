import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/firebase/collections.dart';
import '../../auth/data/models/app_user_model.dart';
import '../../auth/domain/entities/app_user.dart';
import '../../auth/domain/entities/user_role.dart';
import '../../auth/domain/services/role_password.dart';
import '../domain/store_account.dart';

/// Akun toko yang dibuat Owner. Login: nomor HP + password, disimpan di
/// `distributors/{d}/customer_logins/{hp}` = {uid, salt, hash}. Profil tetap di `users/{uid}`.
class StoreAccountRepository {
  StoreAccountRepository(this._db);

  final FirebaseFirestore _db;

  static const _timeout = Duration(seconds: 20);

  CollectionReference<Map<String, dynamic>> _logins(String distributorId) =>
      _db.collection(Collections.distributors).doc(distributorId).collection(Collections.customerLogins);

  CollectionReference<Map<String, dynamic>> get _users => _db.collection(Collections.users);

  static String _phoneOrThrow(String phone) {
    final normalized = normalizePhone(phone);
    if (normalized.isEmpty) throw const AppException('Nomor HP tidak valid. Contoh: 0812xxxxxxx.');
    return normalized;
  }

  /// Masuk sebagai toko. Melempar [AppException] dengan pesan yang bisa ditampilkan.
  Future<AppUser> signIn(String distributorId, String phone, String password) async {
    final normalized = normalizePhone(phone);
    if (normalized.isEmpty) throw const AppException('Nomor HP tidak valid.');
    final login = await _logins(distributorId).doc(normalized).get(const GetOptions(source: Source.server)).timeout(_timeout);
    final saved = RolePassword.fromMap(login.data());
    final uid = login.data()?['uid'];
    if (saved == null || uid is! String || !saved.verify(password)) {
      throw const AppException('Nomor HP atau password salah.');
    }
    final profile = await _users.doc(uid).get(const GetOptions(source: Source.server)).timeout(_timeout);
    final data = profile.data();
    if (data == null) throw const AppException('Akun toko tidak ditemukan. Hubungi distributor.');
    final user = AppUserModel.fromMap(uid, data);
    if (user.role != UserRole.customer || user.distributorId != distributorId) {
      throw const AppException('Akun ini bukan akun toko distributor ini.');
    }
    if (!user.active) throw const AppException('Akun toko dinonaktifkan. Hubungi distributor.');
    return user;
  }

  /// Nomor HP yang sudah punya login di distributor ini → uid tokonya.
  Stream<Map<String, String>> watchLogins(String distributorId) => _logins(distributorId).snapshots().map(
        (snap) => {
          for (final d in snap.docs)
            if (d.data()['uid'] case final String uid) d.id: uid,
        },
      );

  /// Owner membuat akun toko baru lengkap dengan login.
  Future<void> createAccount({
    required String distributorId,
    required String storeName,
    required String ownerName,
    required String phone,
    required String address,
    required String password,
  }) async {
    if (storeName.trim().isEmpty) throw const AppException('Nama toko wajib diisi.');
    if (RolePassword.validate(password) case final error?) throw AppException(error);
    final normalized = _phoneOrThrow(phone);
    final userRef = _users.doc();
    final loginRef = _logins(distributorId).doc(normalized);
    final user = AppUser(
      uid: userRef.id,
      name: ownerName.trim().isEmpty ? storeName.trim() : ownerName.trim(),
      email: '',
      role: UserRole.customer,
      distributorId: distributorId,
      storeName: storeName.trim(),
      phone: normalized,
      address: address.trim(),
    );
    await _db.runTransaction((tx) async {
      if ((await tx.get(loginRef)).exists) throw const AppException('Nomor HP ini sudah dipakai toko lain.');
      tx.set(userRef, {...AppUserModel.toMap(user), 'createdAt': FieldValue.serverTimestamp()});
      tx.set(loginRef, _loginMap(user.uid, password));
    }).timeout(_timeout);
  }

  /// Ubah profil toko. Bila nomor HP berubah, login ikut pindah ke nomor baru.
  Future<void> updateAccount(
    AppUser user, {
    required String storeName,
    required String ownerName,
    required String phone,
    required String address,
  }) async {
    if (storeName.trim().isEmpty) throw const AppException('Nama toko wajib diisi.');
    final normalized = _phoneOrThrow(phone);
    final oldPhone = normalizePhone(user.phone);
    final logins = _logins(user.distributorId);
    await _db.runTransaction((tx) async {
      final oldLogin = oldPhone.isEmpty ? null : await tx.get(logins.doc(oldPhone));
      final ownsOld = oldLogin != null && oldLogin.data()?['uid'] == user.uid;
      if (normalized != oldPhone) {
        final target = await tx.get(logins.doc(normalized));
        if (target.exists) throw const AppException('Nomor HP ini sudah dipakai toko lain.');
        if (ownsOld) {
          tx.set(logins.doc(normalized), {...oldLogin.data()!, 'updatedAt': FieldValue.serverTimestamp()});
          tx.delete(logins.doc(oldPhone));
        }
      }
      tx.update(_users.doc(user.uid), {
        'storeName': storeName.trim(),
        'name': ownerName.trim().isEmpty ? storeName.trim() : ownerName.trim(),
        'phone': normalized,
        'address': address.trim(),
      });
    }).timeout(_timeout);
  }

  /// Buat / ganti password login toko (juga untuk toko lama yang belum punya login).
  Future<void> setPassword(AppUser user, String password) async {
    if (RolePassword.validate(password) case final error?) throw AppException(error);
    final normalized = _phoneOrThrow(user.phone);
    final ref = _logins(user.distributorId).doc(normalized);
    await _db.runTransaction((tx) async {
      final existing = await tx.get(ref);
      final owner = existing.data()?['uid'];
      if (existing.exists && owner != user.uid) throw const AppException('Nomor HP ini sudah dipakai toko lain.');
      tx.set(ref, _loginMap(user.uid, password));
    }).timeout(_timeout);
  }

  static Map<String, dynamic> _loginMap(String uid, String password) => {
        'uid': uid,
        ...RolePassword.create(password).toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

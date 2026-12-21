import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/viewmodel/action_view_model.dart';
import '../../auth_providers.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/services/role_password.dart';
import '../../../distributors/domain/distributor.dart';
import '../../../store/store_providers.dart';

class AuthViewModel extends ActionViewModel {
  Future<bool> signIn(String email, String password) =>
      run(() => ref.read(authRepositoryProvider).signIn(email: email, password: password));

  Future<bool> register({
    required String distributorId,
    required String name,
    required String storeName,
    required String phone,
    required String address,
    required String email,
    required String password,
  }) =>
      run(() => ref.read(authRepositoryProvider).registerCustomer(
            distributorId: distributorId,
            name: name,
            storeName: storeName,
            phone: phone,
            address: address,
            email: email,
            password: password,
          ));

  /// Mode pilot: masuk tanpa login sebagai [role] di [distributor].
  /// [role] Owner Kopi = Customer uji nomor [customer] yang langsung membuka POS kopinya.
  Future<bool> selectRole(Distributor distributor, UserRole role, {int customer = 1}) => run(() async {
        ref.read(cafeModeProvider.notifier).set(role == UserRole.cafeOwner);
        final loginRole = role == UserRole.cafeOwner ? UserRole.customer : role;
        await ref.read(demoAuthRepositoryProvider).selectRole(distributor, loginRole, customer: customer);
      });

  /// Mode pilot: cek password Owner / SPV ([saved] = hasil baca sebelum dialog dibuka).
  /// Owner tanpa password tersimpan: [password] disimpan sebagai password baru.
  /// Mengembalikan pesan kesalahan, atau null bila boleh masuk (lanjutkan dengan [selectRole]).
  Future<String?> unlockRole(Distributor distributor, UserRole role, RolePasswords saved, String password) async {
    if (role == UserRole.owner && !saved.isSet(UserRole.owner)) {
      if (RolePassword.validate(password) case final error?) return error;
      try {
        await ref
            .read(rolePasswordRepositoryProvider)
            .save(distributor.id, UserRole.owner, password);
      } catch (_) {
        return 'Password belum tersimpan. Cek koneksi internet lalu coba lagi.';
      }
      return null;
    }
    return roleLoginError(saved, role, password);
  }

  /// Mode pilot: toko masuk dengan nomor HP + password buatan Owner.
  /// Mengembalikan pesan kesalahan, atau null bila berhasil masuk.
  Future<String?> signInStore(Distributor distributor, String phone, String password) async {
    try {
      final user = await ref.read(storeAccountRepositoryProvider).signIn(distributor.id, phone, password);
      ref.read(cafeModeProvider.notifier).set(false);
      ref.read(demoAuthRepositoryProvider).signInAs(user);
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Belum bisa masuk. Cek koneksi internet lalu coba lagi.';
    }
  }

  /// Mode pilot: membuat distributor baru. Mengembalikan null bila gagal.
  Future<Distributor?> createDistributor(String name) async {
    Distributor? created;
    final ok = await run(() async => created = await ref.read(demoAuthRepositoryProvider).createDistributor(name));
    return ok ? created : null;
  }

  Future<bool> registerDistributor({
    required String ownerName,
    required String distributorName,
    required String phone,
    required String email,
    required String password,
  }) =>
      run(() => ref.read(authRepositoryProvider).registerDistributor(
            ownerName: ownerName,
            distributorName: distributorName,
            phone: phone,
            email: email,
            password: password,
          ));

  Future<bool> resetPassword(String email) =>
      run(() => ref.read(authRepositoryProvider).sendPasswordReset(email));

  /// Masuk / keluar POS kopi milik Customer yang sedang login.
  void setCafeMode(bool on) => ref.read(cafeModeProvider.notifier).set(on);

  Future<void> signOut() {
    ref.read(cafeModeProvider.notifier).set(false);
    return ref.read(authRepositoryProvider).signOut();
  }
}

final authViewModelProvider = NotifierProvider<AuthViewModel, AsyncValue<void>>(AuthViewModel.new);

class UserManagementViewModel extends ActionViewModel {
  Future<bool> changeRole(AppUser user, UserRole role) =>
      run(() => ref.read(userRepositoryProvider).updateRole(user.uid, role));

  Future<bool> setActive(AppUser user, bool active) =>
      run(() => ref.read(userRepositoryProvider).setActive(user.uid, active));
}

/// Owner mengatur password masuk Owner dan SPV distributornya.
class RolePasswordViewModel extends ActionViewModel {
  Future<bool> changeOwnerPassword({required String current, required String password, required String confirm}) =>
      run(() async {
        final user = ref.read(currentUserProvider);
        if (!user.isOwner) throw const AppException('Hanya Owner yang boleh mengganti password.');
        final repo = ref.read(rolePasswordRepositoryProvider);
        final saved = await repo.read(user.distributorId);
        if (saved.isSet(UserRole.owner) && roleLoginError(saved, UserRole.owner, current) != null) {
          throw const AppException('Password Owner saat ini salah.');
        }
        if (RolePassword.validate(password, confirm: confirm) case final error?) throw AppException(error);
        await repo.save(user.distributorId, UserRole.owner, password);
      });

  Future<bool> setSpvPassword({required String password, required String confirm}) => run(() async {
        final user = ref.read(currentUserProvider);
        if (!user.isOwner) throw const AppException('Hanya Owner yang boleh mengatur password SPV.');
        if (RolePassword.validate(password, confirm: confirm) case final error?) throw AppException(error);
        await ref.read(rolePasswordRepositoryProvider).save(user.distributorId, UserRole.spv, password);
      });
}

final rolePasswordViewModelProvider =
    NotifierProvider<RolePasswordViewModel, AsyncValue<void>>(RolePasswordViewModel.new);

final userManagementViewModelProvider =
    NotifierProvider<UserManagementViewModel, AsyncValue<void>>(UserManagementViewModel.new);

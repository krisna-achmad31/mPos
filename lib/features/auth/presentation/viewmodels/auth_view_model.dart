import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/viewmodel/action_view_model.dart';
import '../../auth_providers.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/services/role_password.dart';
import '../../../distributors/domain/distributor.dart';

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

  /// Mode pilot: masuk sebagai Owner / SPV dengan password distributor itu.
  /// [newPassword] = Owner pertama kali membuat password (belum ada password tersimpan).
  Future<bool> selectProtectedRole(Distributor distributor, UserRole role, String password, {bool newPassword = false}) =>
      run(() async {
        final repo = ref.read(rolePasswordRepositoryProvider);
        final saved = await repo.read(distributor.id);
        if (newPassword && role == UserRole.owner && !saved.isSet(UserRole.owner)) {
          if (RolePassword.validate(password) case final error?) throw AppException(error);
          await repo.save(distributor.id, UserRole.owner, password);
        } else if (roleLoginError(saved, role, password) case final error?) {
          throw AppException(error);
        }
        await ref.read(demoAuthRepositoryProvider).selectRole(distributor, role);
      });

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

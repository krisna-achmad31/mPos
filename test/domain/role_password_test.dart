import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpos/core/router/app_shell.dart';
import 'package:mpos/features/auth/domain/entities/user_role.dart';
import 'package:mpos/features/auth/domain/services/role_password.dart';
import 'package:mpos/features/sales/presentation/sales_paths.dart';

void main() {
  group('RolePassword', () {
    test('password benar lolos, salah ditolak, teks asli tidak disimpan', () {
      final p = RolePassword.create('rahasia1', random: Random(1));
      expect(p.verify('rahasia1'), isTrue);
      expect(p.verify('Rahasia1'), isFalse);
      expect(p.toMap().values.join(), isNot(contains('rahasia1')));
    });

    test('salt berbeda menghasilkan hash berbeda untuk password sama', () {
      final a = RolePassword.create('1234', random: Random(1));
      final b = RolePassword.create('1234', random: Random(2));
      expect(a.hash, isNot(b.hash));
    });

    test('validasi panjang dan konfirmasi', () {
      expect(RolePassword.validate('123'), isNotNull);
      expect(RolePassword.validate('1234'), isNull);
      expect(RolePassword.validate('1234', confirm: '1235'), isNotNull);
      expect(RolePassword.validate('1234', confirm: '1234'), isNull);
    });

    test('dibaca ulang dari map Firestore', () {
      final saved = RolePassword.create('kasir99');
      final all = RolePasswords.fromMap({'spv': saved.toMap(), 'owner': 'rusak'});
      expect(all.isSet(UserRole.spv), isTrue);
      expect(all.isSet(UserRole.owner), isFalse);
      expect(all[UserRole.spv]!.verify('kasir99'), isTrue);
    });
  });

  group('roleLoginError', () {
    final passwords = RolePasswords({
      UserRole.owner: RolePassword.create('owner123'),
    });

    test('Owner dengan password benar boleh masuk, salah ditolak', () {
      expect(roleLoginError(passwords, UserRole.owner, 'owner123'), isNull);
      expect(roleLoginError(passwords, UserRole.owner, 'salah'), 'Password salah.');
    });

    test('SPV tidak bisa masuk sebelum Owner membuat password SPV', () {
      expect(roleLoginError(passwords, UserRole.spv, ''), contains('Minta Owner'));
    });

    test('Customer tidak memakai password', () {
      expect(roleLoginError(const RolePasswords(), UserRole.customer, ''), isNull);
    });
  });

  test('menu SPV hanya kasir, nota hari ini, dan printer', () {
    expect(navFor(UserRole.spv).map((i) => i.path), ['/spv', '/spv/invoices', '/spv/printer']);
    expect(salesBasePath(UserRole.spv), '/spv');
    expect(salesBasePath(UserRole.owner), '/owner');
    expect(salesBasePath(UserRole.customer), '/shop');
  });
}

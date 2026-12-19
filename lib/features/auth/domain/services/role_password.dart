import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../entities/user_role.dart';

/// Password masuk Owner / SPV di mode pilot. Disimpan sebagai salt + hash SHA-256, bukan teks asli.
class RolePassword {
  const RolePassword({required this.salt, required this.hash});

  factory RolePassword.create(String password, {Random? random}) {
    final salt = newSalt(random ?? Random.secure());
    return RolePassword(salt: salt, hash: hashOf(salt, password));
  }

  final String salt;
  final String hash;

  bool verify(String password) => hashOf(salt, password) == hash;

  static String newSalt(Random random) =>
      base64Url.encode(List<int>.generate(16, (_) => random.nextInt(256)));

  static String hashOf(String salt, String password) => sha256.convert(utf8.encode('$salt:$password')).toString();

  Map<String, String> toMap() => {'salt': salt, 'hash': hash};

  static RolePassword? fromMap(Object? map) {
    if (map is! Map) return null;
    final salt = map['salt'], hash = map['hash'];
    return salt is String && hash is String && hash.isNotEmpty ? RolePassword(salt: salt, hash: hash) : null;
  }

  static const minLength = 4;

  /// Pesan kesalahan, atau null bila password boleh dipakai.
  static String? validate(String password, {String? confirm}) {
    if (password.length < minLength) return 'Password minimal $minLength karakter.';
    if (confirm != null && confirm != password) return 'Konfirmasi password tidak sama.';
    return null;
  }
}

/// Password per role satu distributor. Role yang tidak ada di sini belum punya password.
class RolePasswords {
  const RolePasswords([this.byRole = const {}]);

  final Map<UserRole, RolePassword> byRole;

  /// Role yang wajib memakai password saat masuk.
  static const protectedRoles = {UserRole.owner, UserRole.spv};

  RolePassword? operator [](UserRole role) => byRole[role];

  bool isSet(UserRole role) => byRole.containsKey(role);

  factory RolePasswords.fromMap(Map<String, dynamic>? data) => RolePasswords({
        for (final role in protectedRoles)
          role: ?RolePassword.fromMap(data?[role.name]),
      });
}

/// Pesan kesalahan saat masuk sebagai [role] dengan [password], atau null bila boleh masuk.
/// Owner tanpa password harus membuat password dulu ([RolePasswords.isSet] = false), bukan lewat sini.
String? roleLoginError(RolePasswords passwords, UserRole role, String password) {
  if (!RolePasswords.protectedRoles.contains(role)) return null;
  final saved = passwords[role];
  if (saved == null) {
    return role == UserRole.spv
        ? 'Password SPV belum dibuat. Minta Owner membuatnya di menu Pengaturan.'
        : 'Password ${role.label} belum dibuat.';
  }
  return saved.verify(password) ? null : 'Password salah.';
}

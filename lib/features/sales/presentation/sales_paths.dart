import '../../auth/domain/entities/user_role.dart';

/// Awal alamat halaman penjualan (kasir, nota, struk) untuk tiap role.
String salesBasePath(UserRole role) => switch (role) {
      UserRole.owner => '/owner',
      UserRole.spv => '/spv',
      _ => '/shop',
    };

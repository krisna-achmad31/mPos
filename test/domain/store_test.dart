import 'package:flutter_test/flutter_test.dart';
import 'package:mpos/core/router/app_shell.dart';
import 'package:mpos/features/auth/domain/entities/user_role.dart';
import 'package:mpos/features/backup/domain/backup_groups.dart';
import 'package:mpos/features/store/domain/store_account.dart';
import 'package:mpos/features/store/domain/store_entities.dart';

void main() {
  group('normalizePhone', () {
    test('format umum disamakan jadi 08…', () {
      expect(normalizePhone('0812-3456-7890'), '081234567890');
      expect(normalizePhone('+62 812 3456 7890'), '081234567890');
      expect(normalizePhone('6281234567890'), '081234567890');
      expect(normalizePhone('81234567890'), '081234567890');
    });

    test('bukan nomor HP ditolak', () {
      expect(normalizePhone(''), '');
      expect(normalizePhone('12345'), '');
      expect(normalizePhone('abc'), '');
    });
  });

  test('status request: baru & diproses masih perlu dibalas', () {
    expect(RequestStatus.pending.isOpen, isTrue);
    expect(RequestStatus.processing.isOpen, isTrue);
    expect(RequestStatus.available.isOpen, isFalse);
    expect(RequestStatus.rejected.isOpen, isFalse);
    expect(RequestStatus.fromName('aneh'), RequestStatus.pending);
  });

  test('jumlah chat belum dibaca Owner', () {
    const threads = [
      ChatThread(customerId: 'a', customerName: 'A', unreadForOwner: 2),
      ChatThread(customerId: 'b', customerName: 'B', unreadForCustomer: 5),
      ChatThread(customerId: 'c', customerName: 'C', unreadForOwner: 1),
    ];
    expect(unreadForOwner(threads), 3);
  });

  test('menu toko sederhana: beranda, keranjang, pesanan, request, nota, chat', () {
    expect(navFor(UserRole.customer).map((i) => i.path), [
      '/shop',
      '/shop/cart',
      '/shop/orders',
      '/shop/requests',
      '/shop/invoices',
      '/shop/chat',
    ]);
  });

  test('Owner punya menu toko pelanggan', () {
    final paths = navFor(UserRole.owner).map((i) => i.path);
    expect(paths, containsAll(['/owner/stores', '/owner/banners', '/owner/requests', '/owner/chats']));
  });

  test('data toko ikut backup', () {
    expect(BackupGroup.allCollections, containsAll(['customer_logins', 'banners', 'product_requests', 'chats']));
  });
}

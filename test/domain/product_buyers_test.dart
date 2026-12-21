import 'package:flutter_test/flutter_test.dart';
import 'package:mpos/features/pricing/domain/services/pricing_service.dart';
import 'package:mpos/features/products/presentation/widgets/product_buyers_section.dart';
import 'package:mpos/features/sales/domain/entities/cart_line.dart';
import 'package:mpos/features/sales/domain/entities/invoice.dart';
import 'package:mpos/features/sales/domain/services/product_buyers.dart';
import 'package:mpos/features/sales/domain/services/sale_calculator.dart';

CartLine _line(String id, int qty, int price, {int discount = 0}) => CartLine(
  productId: id,
  name: id,
  unit: 'pcs',
  qty: qty,
  unitPrice: price,
  priceType: PriceType.retail,
  trackStock: true,
  discountAmount: discount,
);

Invoice _inv(String id, String customer, DateTime at, List<CartLine> lines, {String? customerId, bool voided = false}) =>
    Invoice(
      id: id,
      number: id,
      source: InvoiceSource.pos,
      customerName: customer,
      customerId: customerId,
      lines: lines,
      totals: SaleCalculator.totals(lines),
      paid: 0,
      change: 0,
      createdAt: at,
      voided: voided,
    );

void main() {
  final invoices = [
    _inv('1', 'Tropis', DateTime(2026, 12, 1), [_line('fanta', 2, 5000), _line('cola', 1, 6000)], customerId: 'c1'),
    _inv('2', 'Tropis Cafe', DateTime(2026, 12, 10), [_line('fanta', 3, 5000, discount: 1000)], customerId: 'c1'),
    _inv('3', 'UMUM', DateTime(2026, 12, 5), [_line('fanta', 1, 5000)]),
    _inv('4', 'Umum', DateTime(2026, 12, 6), [_line('fanta', 1, 5000)]),
    _inv('5', 'Haka', DateTime(2026, 12, 7), [_line('fanta', 9, 5000)], customerId: 'c2', voided: true),
    _inv('6', 'Haka', DateTime(2026, 12, 8), [_line('cola', 4, 6000)], customerId: 'c2'),
  ];

  test('menjumlahkan per toko, terbanyak di atas, nota batal & produk lain diabaikan', () {
    final buyers = productBuyers(invoices, 'fanta');
    // Nama yang tampil diambil dari nota terbaru tiap toko.
    expect(buyers.map((b) => b.name), ['Tropis Cafe', 'Umum']);

    final tropis = buyers.first;
    expect(tropis.qty, 5);
    expect(tropis.total, 2 * 5000 + 3 * 5000 - 1000);
    expect(tropis.invoiceCount, 2);
    expect(tropis.lastPurchase, DateTime(2026, 12, 10));
  });

  test('pembeli tanpa akun digabung berdasarkan nama (tidak peka huruf besar)', () {
    final umum = productBuyers(invoices, 'fanta').last;
    expect(umum.qty, 2);
    expect(umum.invoiceCount, 2);
  });

  test('produk yang belum pernah dibeli menghasilkan daftar kosong', () {
    expect(productBuyers(invoices, 'sprite'), isEmpty);
  });

  test('periode berakhir hari ini dan mencakup jumlah hari penuh', () {
    final r = BuyerPeriod.month1.rangeUntil(DateTime(2026, 12, 21, 15));
    expect(r.end, DateTime(2026, 12, 21));
    expect(r.start, DateTime(2026, 11, 22));
    expect(r.duration.inDays + 1, 30);
  });
}

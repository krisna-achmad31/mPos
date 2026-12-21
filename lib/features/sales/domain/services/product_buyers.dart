import '../entities/invoice.dart';

/// Satu toko yang membeli sebuah produk dalam periode tertentu.
class ProductBuyer {
  const ProductBuyer({
    required this.name,
    required this.qty,
    required this.total,
    required this.invoiceCount,
    required this.lastPurchase,
  });

  final String name;

  /// Jumlah unit dasar yang dibeli (kemasan sudah dihitung ke unit).
  final int qty;

  /// Nilai pembelian setelah diskon baris.
  final int total;
  final int invoiceCount;
  final DateTime lastPurchase;
}

/// Toko yang membeli [productId] dari [invoices], terbanyak di atas. Nota batal diabaikan.
/// Toko dikenali dari akun pelanggan; pembeli tanpa akun (mis. UMUM) dari namanya.
List<ProductBuyer> productBuyers(Iterable<Invoice> invoices, String productId) {
  final acc = <String, _Acc>{};
  for (final inv in invoices) {
    if (inv.voided) continue;
    final lines = inv.lines.where((l) => l.productId == productId);
    if (lines.isEmpty) continue;
    final name = inv.customerName.trim().isEmpty ? 'Tanpa nama' : inv.customerName.trim();
    final key = inv.customerId ?? 'name:${name.toLowerCase()}';
    final a = acc.putIfAbsent(key, () => _Acc(name));
    for (final l in lines) {
      a.qty += l.qty;
      a.total += l.net;
    }
    a.invoices++;
    if (a.last == null || inv.createdAt.isAfter(a.last!)) {
      a.last = inv.createdAt;
      a.name = name; // nama toko terbaru
    }
  }
  final list = [
    for (final a in acc.values)
      ProductBuyer(name: a.name, qty: a.qty, total: a.total, invoiceCount: a.invoices, lastPurchase: a.last!),
  ];
  list.sort((x, y) {
    final byQty = y.qty.compareTo(x.qty);
    return byQty != 0 ? byQty : y.lastPurchase.compareTo(x.lastPurchase);
  });
  return list;
}

class _Acc {
  _Acc(this.name);

  String name;
  int qty = 0;
  int total = 0;
  int invoices = 0;
  DateTime? last;
}

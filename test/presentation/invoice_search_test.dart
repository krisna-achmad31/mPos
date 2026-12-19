import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mpos/features/sales/domain/entities/invoice.dart';
import 'package:mpos/features/sales/domain/services/sale_calculator.dart';
import 'package:mpos/features/sales/presentation/views/invoices_view.dart';

Invoice _inv(String number, String customer, DateTime at) => Invoice(
  id: number,
  number: number,
  source: InvoiceSource.pos,
  customerName: customer,
  lines: const [],
  totals: SaleCalculator.totals(const []),
  paid: 0,
  change: 0,
  createdAt: at,
);

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  final list = [
    _inv('INV-20261219-0009', 'Tropis', DateTime(2026, 12, 19, 23, 59)),
    _inv('INV-20261219-0001', 'Sun.Art', DateTime(2026, 12, 19, 8)),
    _inv('INV-20261218-0006', 'Tropis', DateTime(2026, 12, 18, 10)),
    _inv('INV-20261201-0001', 'Haka', DateTime(2026, 12, 1)),
  ];

  test('tanpa filter semua nota tampil', () {
    expect(searchInvoices(list), hasLength(4));
  });

  test('nama toko tidak peka huruf besar dan cocok sebagian', () {
    expect(searchInvoices(list, query: ' tROP ').map((i) => i.number), ['INV-20261219-0009', 'INV-20261218-0006']);
  });

  test('bisa cari nomor nota', () {
    expect(searchInvoices(list, query: '20261218').single.customerName, 'Tropis');
  });

  test('rentang tanggal inklusif termasuk akhir hari terakhir', () {
    final r = DateTimeRange(start: DateTime(2026, 12, 18), end: DateTime(2026, 12, 19));
    expect(searchInvoices(list, range: r), hasLength(3));
  });

  test('rentang tanggal dan nama toko digabung', () {
    final r = DateTimeRange(start: DateTime(2026, 12, 19), end: DateTime(2026, 12, 19));
    expect(searchInvoices(list, range: r, query: 'tropis').single.number, 'INV-20261219-0009');
  });

  test('label rentang satu hari dan beberapa hari', () {
    expect(
      formatDateRange(DateTimeRange(start: DateTime(2026, 12, 19), end: DateTime(2026, 12, 19))),
      isNot(contains('–')),
    );
    expect(formatDateRange(DateTimeRange(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 19))), contains('–'));
  });
}

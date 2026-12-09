import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../sales/domain/entities/invoice.dart';
import '../../settings/domain/store_settings.dart';
import '../domain/cafe.dart';
import 'bluetooth_printer.dart';
import 'escpos.dart';
import 'receipt_layout.dart';

/// Mencetak struk kasir: ke printer thermal Bluetooth bila sudah dipilih,
/// selain itu lewat dialog cetak sistem dengan kertas gulungan 58/80 mm (web / desktop / printer USB).
class ReceiptPrinter {
  ReceiptPrinter([BluetoothPrinter? bluetooth]) : _bluetooth = bluetooth ?? BluetoothPrinter();

  final BluetoothPrinter _bluetooth;

  bool get bluetoothSupported => _bluetooth.supported;

  Future<List<PrinterDevice>> pairedDevices() => _bluetooth.pairedDevices();

  Future<void> print({
    required Invoice invoice,
    required StoreSettings store,
    required CafeSettings settings,
    bool reprint = false,
  }) {
    final lines = ReceiptLayout.build(invoice: invoice, store: store, width: settings.charsPerLine, reprint: reprint);
    return printLines(lines, name: invoice.number, paperWidth: settings.paperWidth, printerAddress: settings.printerAddress);
  }

  /// Struk uji dari halaman pengaturan.
  Future<void> printTest({required StoreSettings store, required CafeSettings settings}) => printLines(
        testLines(storeName: store.storeName.isEmpty ? 'POS Kopi' : store.storeName, paperWidth: settings.paperWidth),
        name: 'Tes printer',
        paperWidth: settings.paperWidth,
        printerAddress: settings.printerAddress,
      );

  /// Mengirim [lines] ke printer Bluetooth [printerAddress] (aplikasi HP), atau lewat dialog cetak
  /// sistem dengan kertas gulungan bila Bluetooth tidak tersedia / belum dipilih (web, printer USB).
  Future<void> printLines(
    List<ReceiptLine> lines, {
    required String name,
    required int paperWidth,
    String printerAddress = '',
  }) async {
    if (_bluetooth.supported && printerAddress.isNotEmpty) {
      await _bluetooth.printBytes(printerAddress, EscPos.encode(lines));
      return;
    }
    await Printing.layoutPdf(name: name, format: _format(paperWidth), onLayout: (_) => buildPdf(lines, paperWidth));
  }

  /// Isi struk uji: nama toko, ukuran kertas, dan penggaris karakter untuk cek lebar.
  static List<ReceiptLine> testLines({required String storeName, required int paperWidth}) {
    final w = paperWidth >= 80 ? 48 : 32;
    return [
      ReceiptLine(storeName, align: ReceiptAlign.center, bold: true),
      const ReceiptLine('Tes printer berhasil', align: ReceiptAlign.center),
      ReceiptLine.divider(w),
      ReceiptLine(ReceiptLayout.columns('Kertas', '$paperWidth mm', w)),
      ReceiptLine(ReceiptLayout.columns('Karakter/baris', '$w', w)),
      ReceiptLine('1234567890' * (w ~/ 10) + '1234567890'.substring(0, w % 10)),
    ];
  }

  static PdfPageFormat format(int paperWidth) => _format(paperWidth);

  static PdfPageFormat _format(int paperWidth) => paperWidth >= 80 ? PdfPageFormat.roll80 : PdfPageFormat.roll57;

  /// PDF gulungan dengan huruf monospace, isi sama persis dengan cetakan Bluetooth.
  static Future<Uint8List> buildPdf(List<ReceiptLine> lines, int paperWidth) {
    final format = _format(paperWidth);
    final chars = paperWidth >= 80 ? 48 : 32;
    // Courier: lebar karakter 0,6 × ukuran huruf.
    final fontSize = (format.availableWidth - 8) / (chars * 0.6);
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: format.copyWith(marginLeft: 4, marginRight: 4, marginTop: 8, marginBottom: 8),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            for (final l in lines)
              pw.Text(
                // Huruf yang sama dengan yang diterima printer (di luar ASCII diganti padanannya).
                String.fromCharCodes(EscPos.text(l.text)),
                textAlign: switch (l.align) {
                  ReceiptAlign.left => pw.TextAlign.left,
                  ReceiptAlign.center => pw.TextAlign.center,
                  ReceiptAlign.right => pw.TextAlign.right,
                },
                style: pw.TextStyle(
                  font: l.bold ? pw.Font.courierBold() : pw.Font.courier(),
                  fontSize: l.large ? fontSize * 2 : fontSize,
                ),
              ),
          ],
        ),
      ),
    );
    return doc.save();
  }
}

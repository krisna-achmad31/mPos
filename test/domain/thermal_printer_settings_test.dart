import 'package:flutter_test/flutter_test.dart';
import 'package:mpos/features/cafe/printing/escpos.dart';
import 'package:mpos/features/cafe/printing/receipt_layout.dart';
import 'package:mpos/features/sales/printing/rawbt_launcher.dart';
import 'package:mpos/features/sales/printing/thermal_printer_settings.dart';

void main() {
  test('bawaan 80 mm (48 karakter), buka pratinjau setelah transaksi', () {
    const s = ThermalPrinterSettings();
    expect(s.paperWidth, 80);
    expect(s.charsPerLine, 48);
    expect(s.openAfterCheckout, isTrue);
    expect(s.hasBluetoothPrinter, isFalse);
  });

  test('simpan & baca ulang dari JSON', () {
    const s = ThermalPrinterSettings(
      paperWidth: 58,
      printerName: 'BP-ECO80D',
      printerAddress: 'AA:BB',
      openAfterCheckout: false,
      webConnection: WebPrinterConnection.rawbt,
    );
    expect(ThermalPrinterSettings.fromJson(s.toJson()), s);
  });

  test('data rusak jatuh ke nilai aman', () {
    final s = ThermalPrinterSettings.fromJson({'paperWidth': 99, 'printerName': 3});
    expect(s, const ThermalPrinterSettings());
  });

  test('cara kirim web: bawaan dialog, nama tak dikenal jatuh ke dialog', () {
    expect(const ThermalPrinterSettings().webConnection, WebPrinterConnection.dialog);
    expect(WebPrinterConnection.of('bluetooth'), WebPrinterConnection.bluetooth);
    expect(WebPrinterConnection.of('xyz'), WebPrinterConnection.dialog);
  });

  test('intent RawBT berisi data struk base64 dan paket RawBT', () {
    final bytes = EscPos.encode(const [ReceiptLine('Halo')]);
    final url = RawBt.intentUrl(bytes);
    expect(url, startsWith('intent:base64,'));
    expect(url, endsWith('#Intent;scheme=rawbt;package=ru.a402d.rawbtprinter;end;'));
  });
}

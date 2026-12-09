import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'thermal_print_view_model.dart';
import 'thermal_printer_settings.dart';

enum PrinterReadiness { ready, info, notReady }

/// Ringkasan kondisi printer untuk ditampilkan di halaman Printer dan halaman struk.
class PrinterStatus {
  const PrinterStatus(this.readiness, this.title, this.detail);

  final PrinterReadiness readiness;
  final String title;
  final String detail;

  bool get isReady => readiness != PrinterReadiness.notReady;
}

/// Browser di iPhone / iPad (tidak ada Web Bluetooth maupun RawBT).
bool get isIosBrowser => kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

PrinterStatus printerStatusOf(WidgetRef ref, ThermalPrinterSettings s) {
  if (!kIsWeb) {
    if (!ref.watch(thermalPrinterProvider).bluetoothSupported) {
      return const PrinterStatus(PrinterReadiness.info, 'Dialog cetak', 'Struk dikirim lewat dialog cetak sistem.');
    }
    return s.hasBluetoothPrinter
        ? PrinterStatus(PrinterReadiness.ready, s.printerName, 'Printer Bluetooth terpilih · ${s.printerAddress}')
        : const PrinterStatus(PrinterReadiness.notReady, 'Belum memilih printer', 'Pilih printer Bluetooth yang sudah dipasangkan.');
  }
  switch (s.webConnection) {
    case WebPrinterConnection.dialog:
      return const PrinterStatus(
        PrinterReadiness.info,
        'Dialog cetak browser',
        'Untuk printer yang tersambung kabel USB ke komputer.',
      );
    case WebPrinterConnection.rawbt:
      return isIosBrowser
          ? const PrinterStatus(PrinterReadiness.notReady, 'RawBT tidak ada di iPhone', 'Pakai HP Android atau komputer.')
          : const PrinterStatus(
              PrinterReadiness.info,
              'Lewat aplikasi RawBT',
              'Pastikan printer sudah dipilih dan dites di aplikasi RawBT.',
            );
    case WebPrinterConnection.bluetooth:
      if (!ref.watch(webBluetoothPrinterProvider).supported) {
        return const PrinterStatus(
          PrinterReadiness.notReady,
          'Browser tidak mendukung Bluetooth',
          'Buka aplikasi ini di Google Chrome (Android / komputer).',
        );
      }
      final name = ref.watch(webBluetoothStatusProvider).value;
      return name == null
          ? const PrinterStatus(PrinterReadiness.notReady, 'Belum tersambung', 'Tekan "Sambungkan printer" dan pilih printer.')
          : PrinterStatus(PrinterReadiness.ready, name, 'Tersambung lewat Bluetooth');
  }
}

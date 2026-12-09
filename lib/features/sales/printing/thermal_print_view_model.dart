import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/viewmodel/action_view_model.dart';
import '../../cafe/printing/bluetooth_printer.dart';
import '../../cafe/printing/escpos.dart';
import '../../cafe/printing/receipt_layout.dart';
import '../../cafe/printing/receipt_printer.dart';
import 'rawbt_launcher.dart';
import 'thermal_printer_settings.dart';
import 'web_bluetooth_printer.dart';

/// Printer Bluetooth aplikasi HP (Android / iOS) atau dialog cetak.
final thermalPrinterProvider = Provider((ref) => ReceiptPrinter());

/// Printer Bluetooth dari browser (Web Bluetooth).
final webBluetoothPrinterProvider = Provider((ref) => WebBluetoothPrinter());

/// Nama printer Bluetooth browser yang sedang tersambung; null = belum tersambung.
final webBluetoothStatusProvider = StreamProvider<String?>((ref) async* {
  final printer = ref.watch(webBluetoothPrinterProvider);
  yield printer.connectedName;
  yield* printer.changes;
});

/// Cetak struk thermal Kasir dan mengatur sambungan printer.
class ThermalPrintViewModel extends ActionViewModel {
  String get errorText => '${state.error ?? ''}';

  /// Mengirim baris yang sama persis dengan pratinjau, lewat cara yang dipilih di halaman Printer.
  Future<bool> printLines(List<ReceiptLine> lines, {required String name}) => run(() => _send(lines, name));

  Future<bool> printTest(String storeName) => run(() async {
        final s = await readReady(thermalPrinterSettingsProvider.future);
        await _send(ReceiptPrinter.testLines(storeName: storeName, paperWidth: s.paperWidth), 'Tes printer');
      });

  Future<void> _send(List<ReceiptLine> lines, String name) async {
    final s = await readReady(thermalPrinterSettingsProvider.future);
    if (kIsWeb) {
      switch (s.webConnection) {
        case WebPrinterConnection.bluetooth:
          final ble = ref.read(webBluetoothPrinterProvider);
          // Setelah halaman dimuat ulang sambungan hilang: buka daftar perangkat dari ketukan tombol ini.
          if (ble.connectedName == null) await ble.connect();
          await ble.write(EscPos.encode(lines));
          return;
        case WebPrinterConnection.rawbt:
          RawBt.send(EscPos.encode(lines));
          return;
        case WebPrinterConnection.dialog:
          break;
      }
    }
    await ref
        .read(thermalPrinterProvider)
        .printLines(lines, name: name, paperWidth: s.paperWidth, printerAddress: s.printerAddress);
  }

  /// Menyambung printer Bluetooth dari browser; nama printer bila berhasil.
  Future<String?> connectWebBluetooth() async {
    String? name;
    await run(() async => name = await ref.read(webBluetoothPrinterProvider).connect());
    return name;
  }

  Future<void> disconnectWebBluetooth() => ref.read(webBluetoothPrinterProvider).disconnect();

  /// Printer yang sudah dipasangkan di HP; kosong bila gagal (pesan error ada di state).
  Future<List<PrinterDevice>> pairedDevices() async {
    var devices = <PrinterDevice>[];
    await run(() async => devices = await ref.read(thermalPrinterProvider).pairedDevices());
    return devices;
  }
}

final thermalPrintViewModelProvider =
    NotifierProvider<ThermalPrintViewModel, AsyncValue<void>>(ThermalPrintViewModel.new);

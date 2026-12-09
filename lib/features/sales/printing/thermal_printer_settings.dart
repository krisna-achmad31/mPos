import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cara web mengirim struk ke printer.
enum WebPrinterConnection {
  /// Dialog cetak browser (printer USB di komputer).
  dialog('Dialog cetak (USB)'),

  /// Web Bluetooth langsung dari Chrome (printer BLE).
  bluetooth('Bluetooth dari Chrome'),

  /// Lewat aplikasi Android RawBT (printer Bluetooth klasik).
  rawbt('Aplikasi RawBT');

  const WebPrinterConnection(this.label);

  final String label;

  static WebPrinterConnection of(Object? name) =>
      values.where((v) => v.name == name).firstOrNull ?? WebPrinterConnection.dialog;
}

/// Printer struk thermal Kasir. Disimpan per perangkat, karena printer
/// Bluetooth dipasangkan ke HP / komputer tertentu.
class ThermalPrinterSettings extends Equatable {
  const ThermalPrinterSettings({
    this.paperWidth = 80,
    this.printerName = '',
    this.printerAddress = '',
    this.openAfterCheckout = true,
    this.webConnection = WebPrinterConnection.dialog,
  });

  /// Lebar kertas: 58 atau 80 mm (Blueprint BP-ECO80D = 80 mm).
  final int paperWidth;

  /// Printer Bluetooth terpilih. Kosong = cetak lewat dialog cetak (web / printer USB).
  final String printerName;
  final String printerAddress;

  /// Buka pratinjau struk begitu transaksi Kasir tersimpan.
  final bool openAfterCheckout;

  /// Hanya dipakai di versi web; aplikasi HP memakai printer Bluetooth di atas.
  final WebPrinterConnection webConnection;

  bool get hasBluetoothPrinter => printerAddress.isNotEmpty;

  /// Jumlah karakter per baris struk (huruf standar printer thermal).
  int get charsPerLine => paperWidth >= 80 ? 48 : 32;

  ThermalPrinterSettings copyWith({
    int? paperWidth,
    String? printerName,
    String? printerAddress,
    bool? openAfterCheckout,
    WebPrinterConnection? webConnection,
  }) =>
      ThermalPrinterSettings(
        paperWidth: paperWidth ?? this.paperWidth,
        printerName: printerName ?? this.printerName,
        printerAddress: printerAddress ?? this.printerAddress,
        openAfterCheckout: openAfterCheckout ?? this.openAfterCheckout,
        webConnection: webConnection ?? this.webConnection,
      );

  Map<String, Object> toJson() => {
        'paperWidth': paperWidth,
        'printerName': printerName,
        'printerAddress': printerAddress,
        'openAfterCheckout': openAfterCheckout,
        'webConnection': webConnection.name,
      };

  factory ThermalPrinterSettings.fromJson(Map<String, dynamic> m) => ThermalPrinterSettings(
        paperWidth: m['paperWidth'] == 58 ? 58 : 80,
        printerName: m['printerName'] is String ? m['printerName'] as String : '',
        printerAddress: m['printerAddress'] is String ? m['printerAddress'] as String : '',
        openAfterCheckout: m['openAfterCheckout'] is bool ? m['openAfterCheckout'] as bool : true,
        webConnection: WebPrinterConnection.of(m['webConnection']),
      );

  @override
  List<Object?> get props => [paperWidth, printerName, printerAddress, openAfterCheckout, webConnection];
}

const thermalPrinterStorageKey = 'mpos_thermal_printer';

class ThermalPrinterSettingsController extends AsyncNotifier<ThermalPrinterSettings> {
  @override
  Future<ThermalPrinterSettings> build() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(thermalPrinterStorageKey);
      if (raw == null) return const ThermalPrinterSettings();
      return ThermalPrinterSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Penyimpanan lokal tidak terbaca: pakai bawaan 80 mm.
      return const ThermalPrinterSettings();
    }
  }

  Future<void> save(ThermalPrinterSettings settings) async {
    state = AsyncData(settings);
    try {
      await (await SharedPreferences.getInstance()).setString(thermalPrinterStorageKey, jsonEncode(settings.toJson()));
    } catch (_) {
      // Tetap dipakai selama aplikasi terbuka walau gagal tersimpan.
    }
  }
}

final thermalPrinterSettingsProvider =
    AsyncNotifierProvider<ThermalPrinterSettingsController, ThermalPrinterSettings>(ThermalPrinterSettingsController.new);

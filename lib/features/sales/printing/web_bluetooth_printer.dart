import 'web_bluetooth_printer_stub.dart' if (dart.library.js_interop) 'web_bluetooth_printer_web.dart' as impl;

/// Printer thermal Bluetooth Low Energy (BLE) lewat Web Bluetooth (Chrome Android / desktop).
/// Printer yang hanya punya Bluetooth klasik tidak bisa dipakai dari browser: gunakan RawBT.
abstract interface class WebBluetoothPrinter {
  factory WebBluetoothPrinter() = impl.PlatformWebBluetoothPrinter;

  /// Browser mendukung Web Bluetooth (tidak ada di Safari iPhone / Firefox).
  bool get supported;

  /// Nama printer yang sedang tersambung; null bila belum.
  String? get connectedName;

  /// Berubah saat tersambung (nama) / terputus (null).
  Stream<String?> get changes;

  /// Membuka daftar perangkat dari browser, menyambung, lalu mencari jalur kirim data. Mengembalikan nama printer.
  /// Harus dipanggil dari ketukan tombol.
  Future<String> connect();

  Future<void> disconnect();

  /// Mengirim byte ESC/POS. Melempar AppException bila belum tersambung.
  Future<void> write(List<int> bytes);
}

/// Layanan BLE yang umum dipakai printer thermal. Browser hanya mengizinkan layanan yang disebut di sini.
const knownPrinterServices = [
  '000018f0-0000-1000-8000-00805f9b34fb',
  'e7810a71-73ae-499d-8c15-faa9aef0c3f2',
  '49535343-fe7d-4ae5-8fa9-9fafd205e455',
  '0000ff00-0000-1000-8000-00805f9b34fb',
  '0000ffe0-0000-1000-8000-00805f9b34fb',
  '0000fff0-0000-1000-8000-00805f9b34fb',
  '0000ae30-0000-1000-8000-00805f9b34fb',
  '0000ae00-0000-1000-8000-00805f9b34fb',
  '0000fee7-0000-1000-8000-00805f9b34fb',
  '0000ffb0-0000-1000-8000-00805f9b34fb',
];

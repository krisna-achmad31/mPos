import 'rawbt_launcher_stub.dart' if (dart.library.js_interop) 'rawbt_launcher_web.dart' as impl;

/// Mengirim struk ESC/POS ke aplikasi Android "RawBT", yang meneruskannya ke printer
/// Bluetooth klasik. Bila RawBT belum terpasang, Chrome membuka Play Store.
abstract final class RawBt {
  static const playStoreUrl = 'https://play.google.com/store/apps/details?id=ru.a402d.rawbtprinter';

  /// Alamat intent Android berisi data struk (base64).
  static String intentUrl(List<int> bytes) =>
      'intent:base64,${impl.base64Of(bytes)}#Intent;scheme=rawbt;package=ru.a402d.rawbtprinter;end;';

  static bool get supported => impl.supported;

  static void send(List<int> bytes) => impl.open(intentUrl(bytes));
}

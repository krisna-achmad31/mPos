import '../../../core/error/app_exception.dart';
import 'web_bluetooth_printer.dart';

class PlatformWebBluetoothPrinter implements WebBluetoothPrinter {
  @override
  bool get supported => false;

  @override
  String? get connectedName => null;

  @override
  Stream<String?> get changes => const Stream.empty();

  @override
  Future<String> connect() => throw const AppException('Bluetooth browser hanya tersedia di versi web.');

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> write(List<int> bytes) => throw const AppException('Bluetooth browser hanya tersedia di versi web.');
}

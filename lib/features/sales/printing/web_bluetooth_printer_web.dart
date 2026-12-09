import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../../core/error/app_exception.dart';
import 'web_bluetooth_printer.dart';

@JS('navigator.bluetooth')
external _Bluetooth? get _bluetooth;

extension type _Bluetooth._(JSObject _) implements JSObject {
  external JSPromise<_Device> requestDevice(JSAny options);
}

extension type _Device._(JSObject _) implements web.EventTarget {
  external String? get name;
  external _Gatt? get gatt;
}

extension type _Gatt._(JSObject _) implements JSObject {
  external bool get connected;
  external JSPromise<_Gatt> connect();
  external void disconnect();
  external JSPromise<JSArray<_Service>> getPrimaryServices();
}

extension type _Service._(JSObject _) implements JSObject {
  external JSPromise<JSArray<_Characteristic>> getCharacteristics();
}

extension type _Characteristic._(JSObject _) implements JSObject {
  external _Properties get properties;
  external JSPromise<JSAny?> writeValueWithResponse(JSUint8Array value);
  external JSPromise<JSAny?> writeValueWithoutResponse(JSUint8Array value);
}

extension type _Properties._(JSObject _) implements JSObject {
  external bool get write;
  external bool get writeWithoutResponse;
}

class PlatformWebBluetoothPrinter implements WebBluetoothPrinter {
  // Satu sambungan untuk seluruh aplikasi selama tab terbuka.
  static _Device? _device;
  static _Characteristic? _channel;
  static final _changes = StreamController<String?>.broadcast();
  static JSFunction? _onDisconnect;

  /// Potongan per kirim: aman untuk MTU BLE kebanyakan printer.
  static const _chunk = 100;

  @override
  bool get supported => _bluetooth != null;

  @override
  String? get connectedName {
    final d = _device;
    if (d == null || _channel == null || !(d.gatt?.connected ?? false)) return null;
    return _nameOf(d);
  }

  @override
  Stream<String?> get changes => _changes.stream;

  static String _nameOf(_Device d) {
    final n = d.name?.trim() ?? '';
    return n.isEmpty ? 'Printer Bluetooth' : n;
  }

  @override
  Future<String> connect() async {
    final bluetooth = _bluetooth;
    if (bluetooth == null) {
      throw const AppException(
        'Browser ini tidak mendukung Bluetooth. Gunakan Google Chrome di HP Android, atau pakai RawBT / aplikasi Android.',
      );
    }
    final _Device device;
    try {
      device = await bluetooth
          .requestDevice({'acceptAllDevices': true, 'optionalServices': knownPrinterServices}.jsify()!)
          .toDart;
    } catch (e) {
      final text = '$e';
      if (text.contains('NotFoundError') || text.contains('cancel')) {
        throw const AppException('Tidak ada printer yang dipilih.');
      }
      if (text.contains('SecurityError') || text.contains('NotAllowedError')) {
        throw const AppException('Izin Bluetooth ditolak browser. Izinkan Bluetooth & Lokasi untuk Chrome, lalu coba lagi.');
      }
      throw AppException('Bluetooth tidak bisa dibuka: $text');
    }
    await disconnect();
    final gatt = device.gatt;
    if (gatt == null) throw const AppException('Perangkat ini tidak bisa disambungkan dari browser.');
    try {
      await gatt.connect().toDart;
    } catch (_) {
      throw const AppException('Gagal menyambung. Pastikan printer menyala, dekat, dan tidak sedang tersambung ke HP lain.');
    }
    final channel = await _findChannel(gatt);
    if (channel == null) {
      gatt.disconnect();
      throw const AppException(
        'Printer tersambung tapi tidak menerima data dari browser (kemungkinan hanya Bluetooth klasik). '
        'Gunakan mode RawBT atau aplikasi Android.',
      );
    }
    _device = device;
    _channel = channel;
    final listener = ((web.Event _) {
      _channel = null;
      _changes.add(null);
    }).toJS;
    _onDisconnect = listener;
    device.addEventListener('gattserverdisconnected', listener);
    final name = _nameOf(device);
    _changes.add(name);
    return name;
  }

  static Future<_Characteristic?> _findChannel(_Gatt gatt) async {
    final List<_Service> services;
    try {
      services = (await gatt.getPrimaryServices().toDart).toDart;
    } catch (_) {
      return null;
    }
    _Characteristic? fallback;
    for (final s in services) {
      final List<_Characteristic> chars;
      try {
        chars = (await s.getCharacteristics().toDart).toDart;
      } catch (_) {
        continue;
      }
      for (final c in chars) {
        if (c.properties.write) return c;
        if (c.properties.writeWithoutResponse) fallback ??= c;
      }
    }
    return fallback;
  }

  @override
  Future<void> disconnect() async {
    final d = _device;
    final listener = _onDisconnect;
    if (d != null && listener != null) d.removeEventListener('gattserverdisconnected', listener);
    if (d?.gatt?.connected ?? false) d!.gatt!.disconnect();
    _device = null;
    _channel = null;
    _onDisconnect = null;
    _changes.add(null);
  }

  @override
  Future<void> write(List<int> bytes) async {
    final channel = _channel;
    if (channel == null || connectedName == null) {
      throw const AppException('Printer Bluetooth belum tersambung. Tekan "Sambungkan printer" dulu.');
    }
    final data = Uint8List.fromList(bytes);
    final withResponse = channel.properties.write;
    try {
      for (var i = 0; i < data.length; i += _chunk) {
        final part = data.sublist(i, i + _chunk > data.length ? data.length : i + _chunk).toJS;
        if (withResponse) {
          await channel.writeValueWithResponse(part).toDart;
        } else {
          await channel.writeValueWithoutResponse(part).toDart;
          // Beri waktu printer mengosongkan buffer.
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      }
    } catch (_) {
      throw const AppException('Gagal mengirim struk ke printer. Sambungkan ulang lalu coba lagi.');
    }
  }
}

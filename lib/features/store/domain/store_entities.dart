import 'package:equatable/equatable.dart';

/// Jenis banner di beranda toko.
enum BannerKind {
  promo('Promo'),
  comingSoon('Segera hadir'),
  info('Info');

  const BannerKind(this.label);

  final String label;

  static BannerKind fromName(String? name) =>
      values.firstWhere((k) => k.name == name, orElse: () => BannerKind.info);
}

/// Banner beranda toko yang dikelola Owner.
class StoreBanner extends Equatable {
  const StoreBanner({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.kind = BannerKind.promo,
    this.imageBase64 = '',
    this.productId,
    this.active = true,
    this.sortOrder = 0,
  });

  final String id;
  final String title;
  final String subtitle;
  final BannerKind kind;
  final String imageBase64;

  /// Produk yang dibuka saat banner diketuk (opsional, mis. promo produk tertentu).
  final String? productId;
  final bool active;

  /// Urutan tampil; kecil di depan.
  final int sortOrder;

  StoreBanner copyWith({bool? active, int? sortOrder}) => StoreBanner(
        id: id,
        title: title,
        subtitle: subtitle,
        kind: kind,
        imageBase64: imageBase64,
        productId: productId,
        active: active ?? this.active,
        sortOrder: sortOrder ?? this.sortOrder,
      );

  @override
  List<Object?> get props => [id, title, subtitle, kind, imageBase64, productId, active, sortOrder];
}

/// Status permintaan barang dari toko.
enum RequestStatus {
  pending('Baru'),
  processing('Diproses'),
  available('Tersedia'),
  rejected('Tidak tersedia');

  const RequestStatus(this.label);

  final String label;

  bool get isOpen => this == pending || this == processing;

  static RequestStatus fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => RequestStatus.pending);
}

/// Toko meminta barang yang belum ada / stok habis; Owner membalas.
class ProductRequest extends Equatable {
  const ProductRequest({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.itemName,
    required this.qty,
    required this.createdAt,
    this.note = '',
    this.status = RequestStatus.pending,
    this.reply = '',
    this.updatedAt,
  });

  final String id;
  final String customerId;
  final String customerName;
  final String itemName;

  /// Perkiraan jumlah (teks bebas, mis. "2 karton").
  final String qty;
  final String note;
  final RequestStatus status;
  final String reply;
  final DateTime createdAt;
  final DateTime? updatedAt;

  @override
  List<Object?> get props => [id, itemName, qty, note, status, reply, updatedAt];
}

/// Ringkasan satu percakapan toko ↔ distributor.
class ChatThread extends Equatable {
  const ChatThread({
    required this.customerId,
    required this.customerName,
    this.lastText = '',
    this.lastAt,
    this.lastFromCustomer = false,
    this.unreadForOwner = 0,
    this.unreadForCustomer = 0,
  });

  final String customerId;
  final String customerName;
  final String lastText;
  final DateTime? lastAt;
  final bool lastFromCustomer;
  final int unreadForOwner;
  final int unreadForCustomer;

  @override
  List<Object?> get props => [customerId, customerName, lastText, lastAt, unreadForOwner, unreadForCustomer];
}

class ChatMessage extends Equatable {
  const ChatMessage({
    required this.id,
    required this.fromCustomer,
    required this.senderName,
    required this.text,
    required this.at,
  });

  final String id;
  final bool fromCustomer;
  final String senderName;
  final String text;
  final DateTime at;

  @override
  List<Object?> get props => [id, fromCustomer, text, at];
}

/// Total pesan belum dibaca Owner dari semua toko.
int unreadForOwner(Iterable<ChatThread> threads) => threads.fold(0, (s, t) => s + t.unreadForOwner);

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/firebase/collections.dart';
import '../../../core/firebase/firestore_parsing.dart';
import '../../../core/firebase/tenant_store.dart';
import '../domain/store_entities.dart';

/// Banner, request barang, dan chat antara toko dan distributor.
class FirestoreStoreRepository {
  FirestoreStoreRepository(this._store);

  final TenantStore _store;

  CollectionReference<Map<String, dynamic>> get _banners => _store.col(Collections.banners);
  CollectionReference<Map<String, dynamic>> get _requests => _store.col(Collections.productRequests);
  CollectionReference<Map<String, dynamic>> get _chats => _store.col(Collections.chats);

  // ------------------------------------------------------------------ Banner

  Stream<List<StoreBanner>> watchBanners() => _banners.snapshots().map((snap) {
        final list = [
          for (final d in snap.docs)
            StoreBanner(
              id: d.id,
              title: readString(d.data()['title']),
              subtitle: readString(d.data()['subtitle']),
              kind: BannerKind.fromName(d.data()['kind'] as String?),
              imageBase64: readString(d.data()['imageBase64']),
              productId: readString(d.data()['productId']).isEmpty ? null : readString(d.data()['productId']),
              active: readBool(d.data()['active'], fallback: true),
              sortOrder: readInt(d.data()['sortOrder']),
            ),
        ];
        list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        return list;
      });

  Future<void> saveBanner(StoreBanner b) {
    if (b.title.trim().isEmpty) throw const AppException('Judul banner wajib diisi.');
    final data = {
      'title': b.title.trim(),
      'subtitle': b.subtitle.trim(),
      'kind': b.kind.name,
      'imageBase64': b.imageBase64,
      'productId': b.productId ?? '',
      'active': b.active,
      'sortOrder': b.sortOrder,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    return b.id.isEmpty ? _banners.add(data) : _banners.doc(b.id).set(data, SetOptions(merge: true));
  }

  Future<void> deleteBanner(String id) => _banners.doc(id).delete();

  // ---------------------------------------------------------- Request barang

  Stream<List<ProductRequest>> watchRequests({String? customerId}) {
    final query = customerId == null ? _requests : _requests.where('customerId', isEqualTo: customerId);
    return query.snapshots().map((snap) {
      final list = [
        for (final d in snap.docs)
          ProductRequest(
            id: d.id,
            customerId: readString(d.data()['customerId']),
            customerName: readString(d.data()['customerName']),
            itemName: readString(d.data()['itemName']),
            qty: readString(d.data()['qty']),
            note: readString(d.data()['note']),
            status: RequestStatus.fromName(d.data()['status'] as String?),
            reply: readString(d.data()['reply']),
            createdAt: readDate(d.data()['createdAt']),
            updatedAt: readNullableDate(d.data()['updatedAt']),
          ),
      ];
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> createRequest({
    required String customerId,
    required String customerName,
    required String itemName,
    required String qty,
    required String note,
  }) {
    if (itemName.trim().isEmpty) throw const AppException('Nama barang wajib diisi.');
    return _requests.add({
      'customerId': customerId,
      'customerName': customerName,
      'itemName': itemName.trim(),
      'qty': qty.trim(),
      'note': note.trim(),
      'status': RequestStatus.pending.name,
      'reply': '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> answerRequest(String id, {required RequestStatus status, required String reply}) =>
      _requests.doc(id).update({
        'status': status.name,
        'reply': reply.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Toko membatalkan request yang belum diproses.
  Future<void> cancelRequest(String id) => _requests.doc(id).delete();

  // -------------------------------------------------------------------- Chat

  ChatThread _thread(String id, Map<String, dynamic> m) => ChatThread(
        customerId: id,
        customerName: readString(m['customerName']),
        lastText: readString(m['lastText']),
        lastAt: readNullableDate(m['lastAt']),
        lastFromCustomer: readBool(m['lastFromCustomer']),
        unreadForOwner: readInt(m['unreadForOwner']),
        unreadForCustomer: readInt(m['unreadForCustomer']),
      );

  Stream<List<ChatThread>> watchThreads() => _chats.snapshots().map((snap) {
        final list = [for (final d in snap.docs) _thread(d.id, d.data())];
        list.sort((a, b) => (b.lastAt ?? DateTime(0)).compareTo(a.lastAt ?? DateTime(0)));
        return list;
      });

  Stream<ChatThread?> watchThread(String customerId) =>
      _chats.doc(customerId).snapshots().map((s) => s.exists ? _thread(s.id, s.data()!) : null);

  /// 200 pesan terakhir, terlama di atas.
  Stream<List<ChatMessage>> watchMessages(String customerId) => _chats
      .doc(customerId)
      .collection(Collections.messages)
      .orderBy('at', descending: true)
      .limit(200)
      .snapshots()
      .map((snap) => [
            for (final d in snap.docs.reversed)
              ChatMessage(
                id: d.id,
                fromCustomer: readBool(d.data()['fromCustomer']),
                senderName: readString(d.data()['senderName']),
                text: readString(d.data()['text']),
                // Pesan yang baru dikirim belum punya waktu server.
                at: readNullableDate(d.data()['at']) ?? DateTime.now(),
              ),
          ]);

  Future<void> sendMessage({
    required String customerId,
    required String customerName,
    required bool fromCustomer,
    required String senderName,
    required String text,
  }) {
    final body = text.trim();
    if (body.isEmpty) return Future.value();
    final thread = _chats.doc(customerId);
    return (_store.db.batch()
          ..set(thread.collection(Collections.messages).doc(), {
            'fromCustomer': fromCustomer,
            'senderName': senderName,
            'text': body,
            'at': FieldValue.serverTimestamp(),
          })
          ..set(
            thread,
            {
              'customerName': customerName,
              'lastText': body,
              'lastAt': FieldValue.serverTimestamp(),
              'lastFromCustomer': fromCustomer,
              fromCustomer ? 'unreadForOwner' : 'unreadForCustomer': FieldValue.increment(1),
            },
            SetOptions(merge: true),
          ))
        .commit();
  }

  /// Tandai pesan sudah dibaca oleh sisi toko ([asCustomer]) atau distributor.
  Future<void> markRead(String customerId, {required bool asCustomer}) => _chats
      .doc(customerId)
      .set({asCustomer ? 'unreadForCustomer' : 'unreadForOwner': 0}, SetOptions(merge: true));
}

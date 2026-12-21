import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_providers.dart';
import '../../core/viewmodel/action_view_model.dart';
import '../auth/auth_providers.dart';
import 'data/firestore_store_repository.dart';
import 'data/store_account_repository.dart';
import 'domain/store_entities.dart';

final storeAccountRepositoryProvider = Provider<StoreAccountRepository>(
  (ref) => StoreAccountRepository(ref.watch(firestoreProvider)),
);

/// Nomor HP yang sudah punya login → uid toko (distributor yang sedang login).
final storeLoginsProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(storeAccountRepositoryProvider).watchLogins(ref.watch(currentUserProvider).distributorId),
);

/// Selalu data distributor, juga saat toko membuka POS kopinya.
final storeRepositoryProvider = Provider<FirestoreStoreRepository>(
  (ref) => FirestoreStoreRepository(ref.watch(distributorStoreProvider)),
);

final bannersProvider = StreamProvider<List<StoreBanner>>((ref) => ref.watch(storeRepositoryProvider).watchBanners());

/// Banner aktif untuk beranda toko.
final activeBannersProvider = Provider<List<StoreBanner>>(
  (ref) => [...?ref.watch(bannersProvider).value?.where((b) => b.active)],
);

/// Owner: semua request. Toko: request miliknya.
final productRequestsProvider = StreamProvider<List<ProductRequest>>((ref) {
  final user = ref.watch(currentUserProvider);
  return ref.watch(storeRepositoryProvider).watchRequests(customerId: user.isOwner ? null : user.uid);
});

final chatThreadsProvider = StreamProvider<List<ChatThread>>((ref) => ref.watch(storeRepositoryProvider).watchThreads());

final chatThreadProvider = StreamProvider.family<ChatThread?, String>(
  (ref, customerId) => ref.watch(storeRepositoryProvider).watchThread(customerId),
);

final chatMessagesProvider = StreamProvider.family<List<ChatMessage>, String>(
  (ref, customerId) => ref.watch(storeRepositoryProvider).watchMessages(customerId),
);

/// Aksi singkat fitur toko (simpan banner, balas request, kirim chat) dengan status loading / error.
class StoreActionViewModel extends ActionViewModel {
  Future<bool> act(Future<void> Function(FirestoreStoreRepository repo) action) =>
      run(() => action(ref.read(storeRepositoryProvider)));
}

final storeActionViewModelProvider =
    NotifierProvider<StoreActionViewModel, AsyncValue<void>>(StoreActionViewModel.new);

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/dates.dart';
import '../../../core/widgets/app_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../auth/auth_providers.dart';
import '../../auth/domain/entities/app_user.dart';
import '../domain/store_entities.dart';
import '../store_providers.dart';

/// Owner: daftar percakapan dengan semua toko.
class ChatListView extends ConsumerWidget {
  const ChatListView({super.key});

  Future<void> _startChat(BuildContext context, WidgetRef ref) async {
    final stores = ref.read(customersProvider).value ?? const <AppUser>[];
    final picked = await showDialog<AppUser>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Chat dengan toko'),
        children: [
          if (stores.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Belum ada akun toko.')),
          for (final s in stores)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(s),
              child: Text(s.displayName),
            ),
        ],
      ),
    );
    if (picked != null && context.mounted) context.go('/owner/chats/${picked.uid}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    return PageScaffold(
      title: 'Chat toko',
      subtitle: 'Percakapan dengan toko pelanggan.',
      actions: [
        FilledButton.icon(
          onPressed: () => _startChat(context, ref),
          icon: const Icon(Icons.add_comment_outlined, size: 18),
          label: const Text('Chat baru'),
        ),
      ],
      scrollable: false,
      child: AsyncValueView(
        value: ref.watch(chatThreadsProvider),
        data: (threads) {
          if (threads.isEmpty) {
            return const EmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'Belum ada chat',
              message: 'Chat dari toko akan muncul di sini.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            itemCount: threads.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, i) {
              final t = threads[i];
              final unread = t.unreadForOwner > 0;
              return Material(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    side: BorderSide(color: unread ? theme.colorScheme.primary : tokens.line),
                  ),
                  onTap: () => context.go('/owner/chats/${t.customerId}'),
                  leading: CircleAvatar(child: Text(t.customerName.isEmpty ? '?' : t.customerName.characters.first.toUpperCase())),
                  title: Text(t.customerName, style: unread ? const TextStyle(fontWeight: FontWeight.w700) : null),
                  subtitle: Text(
                    '${t.lastFromCustomer ? '' : 'Anda: '}${t.lastText}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 4,
                    children: [
                      if (t.lastAt != null) Text(_shortTime(t.lastAt!), style: theme.textTheme.bodySmall),
                      if (unread) Badge(label: Text('${t.unreadForOwner}')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

String _shortTime(DateTime at) {
  final now = DateTime.now();
  final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
  return sameDay ? DateFormat('HH:mm').format(at) : formatDate(at);
}

/// Toko: percakapannya sendiri dengan distributor.
class MyChatView extends ConsumerWidget {
  const MyChatView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ChatThreadView(customerId: ref.watch(currentUserProvider).uid);
}

/// Satu percakapan. Toko: dengan distributornya ([customerId] = uid toko itu sendiri).
class ChatThreadView extends ConsumerStatefulWidget {
  const ChatThreadView({super.key, required this.customerId});

  final String customerId;

  @override
  ConsumerState<ChatThreadView> createState() => _ChatThreadViewState();
}

class _ChatThreadViewState extends ConsumerState<ChatThreadView> {
  final _text = TextEditingController();
  var _sending = false;

  /// Jumlah belum dibaca yang sedang ditandai, agar tidak menulis berulang tiap build.
  int _marking = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _asCustomer => !ref.read(currentUserProvider).isOwner;

  String _customerName() {
    final user = ref.read(currentUserProvider);
    if (!user.isOwner) return user.displayName;
    final thread = ref.read(chatThreadProvider(widget.customerId)).value;
    if (thread != null && thread.customerName.isNotEmpty) return thread.customerName;
    final store = ref.read(customersProvider).value?.where((u) => u.uid == widget.customerId).firstOrNull;
    return store?.displayName ?? 'Toko';
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    final user = ref.read(currentUserProvider);
    setState(() => _sending = true);
    try {
      await ref.read(storeRepositoryProvider).sendMessage(
            customerId: widget.customerId,
            customerName: _customerName(),
            fromCustomer: _asCustomer,
            senderName: user.isOwner ? 'Distributor' : user.displayName,
            text: text,
          );
      _text.clear();
    } catch (_) {
      if (mounted) showMessage(context, 'Pesan belum terkirim. Cek koneksi internet.', isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final asCustomer = !user.isOwner;
    final thread = ref.watch(chatThreadProvider(widget.customerId)).value;
    // Buka percakapan = pesan dari pihak lain sudah dibaca.
    final unread = asCustomer ? thread?.unreadForCustomer ?? 0 : thread?.unreadForOwner ?? 0;
    if (unread > 0 && unread != _marking) {
      _marking = unread;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(storeRepositoryProvider).markRead(widget.customerId, asCustomer: asCustomer).ignore(),
      );
    } else if (unread == 0) {
      _marking = 0;
    }
    final title = asCustomer
        ? 'Chat distributor'
        : (thread?.customerName ??
            ref.watch(customersProvider).value?.where((u) => u.uid == widget.customerId).firstOrNull?.displayName ??
            'Chat');

    return PageScaffold(
      leading: asCustomer ? null : BackButton(onPressed: () => context.go('/owner/chats')),
      title: title,
      subtitle: asCustomer
          ? 'Tanya stok, harga, atau pengiriman langsung ke ${ref.watch(currentDistributorProvider).value?.name ?? 'distributor'}.'
          : 'Balasan Anda tampil sebagai "Distributor".',
      scrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AsyncValueView(
              value: ref.watch(chatMessagesProvider(widget.customerId)),
              data: (messages) {
                if (messages.isEmpty) {
                  return EmptyState(
                    icon: Icons.chat_bubble_outline,
                    message: asCustomer ? 'Belum ada pesan. Tulis pertanyaan Anda di bawah.' : 'Belum ada pesan dengan toko ini.',
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final m = messages[messages.length - 1 - i];
                    return _Bubble(message: m, mine: m.fromCustomer == asCustomer);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('chat-input'),
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Tulis pesan…'),
                ),
              ),
              IconButton.filled(
                tooltip: 'Kirim',
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.7),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: mine ? theme.colorScheme.primary : theme.colorScheme.surface,
            border: mine ? null : Border.all(color: tokens.line),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 2,
            children: [
              Text(
                message.text,
                style: theme.textTheme.bodyMedium?.copyWith(color: mine ? theme.colorScheme.onPrimary : tokens.ink),
              ),
              Text(
                _shortTime(message.at),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: mine ? theme.colorScheme.onPrimary.withValues(alpha: 0.75) : tokens.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

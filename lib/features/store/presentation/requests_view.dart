import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/app_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_badge.dart';
import '../../auth/auth_providers.dart';
import '../domain/store_entities.dart';
import '../store_providers.dart';

BadgeTone toneOf(RequestStatus s) => switch (s) {
      RequestStatus.pending => BadgeTone.warning,
      RequestStatus.processing => BadgeTone.info,
      RequestStatus.available => BadgeTone.success,
      RequestStatus.rejected => BadgeTone.neutral,
    };

/// Request barang. Toko: kirim permintaan + pantau balasan. Owner: daftar semua request + balas.
class RequestsView extends ConsumerStatefulWidget {
  const RequestsView({super.key});

  @override
  ConsumerState<RequestsView> createState() => _RequestsViewState();
}

class _RequestsViewState extends ConsumerState<RequestsView> {
  var _openOnly = true;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final owner = user.isOwner;
    ref.listen(storeActionViewModelProvider, (_, next) {
      if (next.hasError) showMessage(context, '${next.error}', isError: true);
    });

    return PageScaffold(
      title: owner ? 'Request toko' : 'Request barang',
      subtitle: owner
          ? 'Barang yang diminta toko pelanggan. Balas agar toko tahu kabarnya.'
          : 'Minta barang yang belum ada atau stoknya habis. Distributor akan membalas di sini.',
      scrollable: false,
      child: AsyncValueView(
        value: ref.watch(productRequestsProvider),
        data: (all) {
          final list = owner && _openOnly ? all.where((r) => r.status.isOpen).toList() : all;
          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            children: [
              if (!owner) ...[const _RequestForm(), const SizedBox(height: AppSpacing.lg)],
              if (owner) ...[
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    ChoiceChip(
                      label: Text('Perlu dibalas (${all.where((r) => r.status.isOpen).length})'),
                      selected: _openOnly,
                      onSelected: (_) => setState(() => _openOnly = true),
                    ),
                    ChoiceChip(
                      label: Text('Semua (${all.length})'),
                      selected: !_openOnly,
                      onSelected: (_) => setState(() => _openOnly = false),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (!owner && all.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text('Request saya', style: Theme.of(context).textTheme.titleMedium),
                ),
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.inbox_outlined,
                  title: owner ? 'Tidak ada request' : null,
                  message: owner
                      ? (_openOnly ? 'Semua request sudah dibalas.' : 'Belum ada toko yang mengirim request.')
                      : 'Belum ada request. Isi form di atas untuk meminta barang.',
                )
              else
                for (final r in list) ...[_RequestCard(request: r, owner: owner), const SizedBox(height: AppSpacing.sm)],
            ],
          );
        },
      ),
    );
  }
}

class _RequestForm extends ConsumerStatefulWidget {
  const _RequestForm();

  @override
  ConsumerState<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends ConsumerState<_RequestForm> {
  final _item = TextEditingController();
  final _qty = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _item.dispose();
    _qty.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final user = ref.read(currentUserProvider);
    final ok = await ref.read(storeActionViewModelProvider.notifier).act(
          (repo) => repo.createRequest(
            customerId: user.uid,
            customerName: user.displayName,
            itemName: _item.text,
            qty: _qty.text,
            note: _note.text,
          ),
        );
    if (!ok || !mounted) return;
    for (final c in [_item, _qty, _note]) {
      c.clear();
    }
    showMessage(context, 'Request terkirim ke distributor');
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(storeActionViewModelProvider).isLoading;
    final phone = context.deviceClass == DeviceClass.phone;
    final item = TextField(
      controller: _item,
      enabled: !busy,
      decoration: const InputDecoration(labelText: 'Nama barang *', hintText: 'mis. Susu UHT 1 liter'),
    );
    final qty = TextField(
      controller: _qty,
      enabled: !busy,
      decoration: const InputDecoration(labelText: 'Jumlah', hintText: 'mis. 2 karton'),
    );
    return SectionCard(
      title: 'Request barang baru',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          if (phone) ...[item, qty] else Row(spacing: AppSpacing.md, children: [Expanded(flex: 2, child: item), Expanded(child: qty)]),
          TextField(
            controller: _note,
            enabled: !busy,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Catatan', hintText: 'Merek, ukuran, atau kapan dibutuhkan'),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: busy ? null : _send,
              icon: busy
                  ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send, size: 18),
              label: const Text('Kirim request'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard({required this.request, required this.owner});

  final ProductRequest request;
  final bool owner;

  Future<void> _answer(BuildContext context) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _AnswerDialog(request: request),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final r = request;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: Text(
                  [r.itemName, if (r.qty.isNotEmpty) r.qty].join(' · '),
                  style: theme.textTheme.titleSmall?.copyWith(color: tokens.ink),
                ),
              ),
              StatusBadge(r.status.label, tone: toneOf(r.status)),
            ],
          ),
          Text(
            [if (owner) r.customerName, formatDateTime(r.createdAt)].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          if (r.note.isNotEmpty) Text('Catatan: ${r.note}', style: theme.textTheme.bodyMedium),
          if (r.reply.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: AppSpacing.xs),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(color: tokens.primaryTint, borderRadius: BorderRadius.circular(AppRadius.control)),
              child: Text('Balasan distributor: ${r.reply}', style: theme.textTheme.bodyMedium),
            ),
          if (owner || r.status == RequestStatus.pending)
            Align(
              alignment: Alignment.centerRight,
              child: owner
                  ? OutlinedButton.icon(
                      onPressed: () => _answer(context),
                      icon: const Icon(Icons.reply, size: 18),
                      label: Text(r.status.isOpen ? 'Balas' : 'Ubah balasan'),
                    )
                  : TextButton(
                      onPressed: () async {
                        final ok = await confirm(context, title: 'Batalkan request?', message: r.itemName);
                        if (ok) await ref.read(storeActionViewModelProvider.notifier).act((repo) => repo.cancelRequest(r.id));
                      },
                      child: const Text('Batalkan'),
                    ),
            ),
        ],
      ),
    );
  }
}

class _AnswerDialog extends ConsumerStatefulWidget {
  const _AnswerDialog({required this.request});

  final ProductRequest request;

  @override
  ConsumerState<_AnswerDialog> createState() => _AnswerDialogState();
}

class _AnswerDialogState extends ConsumerState<_AnswerDialog> {
  late var _status = widget.request.status == RequestStatus.pending ? RequestStatus.processing : widget.request.status;
  late final _reply = TextEditingController(text: widget.request.reply);
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(storeRepositoryProvider)
          .answerRequest(widget.request.id, status: _status, reply: _reply.text)
          .timeout(const Duration(seconds: 20));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is AppException ? e.message : 'Belum tersimpan. Cek koneksi internet lalu coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    return AlertDialog(
      title: Text('Balas ${r.customerName}'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text([r.itemName, if (r.qty.isNotEmpty) r.qty].join(' · '), style: Theme.of(context).textTheme.titleSmall),
            if (r.note.isNotEmpty) Text('Catatan toko: ${r.note}'),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final s in RequestStatus.values.where((s) => s != RequestStatus.pending))
                  ChoiceChip(
                    label: Text(s.label),
                    selected: _status == s,
                    onSelected: _busy ? null : (_) => setState(() => _status = s),
                  ),
              ],
            ),
            TextField(
              controller: _reply,
              enabled: !_busy,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Balasan untuk toko',
                hintText: 'mis. Barang datang Senin, sudah bisa dipesan di katalog',
              ),
            ),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Batal')),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kirim balasan'),
        ),
      ],
    );
  }
}

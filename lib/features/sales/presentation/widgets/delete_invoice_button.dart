import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/viewmodel/action_view_model.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../auth/auth_providers.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/sales_order.dart';
import '../../sales_providers.dart';

class DeleteInvoiceButton extends ConsumerStatefulWidget {
  const DeleteInvoiceButton({super.key, required this.invoice, this.onDeleted});

  final Invoice invoice;
  final VoidCallback? onDeleted;

  @override
  ConsumerState<DeleteInvoiceButton> createState() => _DeleteInvoiceButtonState();
}

class _DeleteInvoiceButtonState extends ConsumerState<DeleteInvoiceButton> {
  bool _busy = false;

  /// Pesanan online yang barangnya sudah diterima toko: stok POS kopi toko ikut ditarik, alasan wajib.
  Future<bool> _receivedByStore() async {
    final orderId = widget.invoice.orderId;
    if (orderId == null) return false;
    try {
      final order = await ref
          .read(salesRepositoryProvider)
          .watchOrder(orderId)
          .first
          .timeout(const Duration(seconds: 15));
      return order?.status == OrderStatus.done;
    } catch (_) {
      return false; // Server tetap menolak tanpa alasan bila ternyata sudah diterima.
    }
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    final received = await _receivedByStore();
    if (!mounted) return;
    setState(() => _busy = false);
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _DeleteInvoiceDialog(invoice: widget.invoice, received: received),
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(salesRepositoryProvider)
          .deleteInvoice(invoiceId: widget.invoice.id, by: ref.read(currentUserProvider), reason: reason);
      if (!mounted) return;
      showMessage(context, 'Transaksi dihapus dan stok dikembalikan');
      widget.onDeleted?.call();
    } catch (error) {
      if (mounted) showMessage(context, cleanErrorMessage(error) ?? '$error', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(currentUserProvider).isOwner) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Hapus transaksi',
      onPressed: _busy ? null : _delete,
      color: Theme.of(context).colorScheme.error,
      icon: _busy
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.delete_outline),
    );
  }
}

/// Konfirmasi hapus nota. Mengembalikan alasan (boleh kosong bila tidak wajib), atau null bila batal.
class _DeleteInvoiceDialog extends StatefulWidget {
  const _DeleteInvoiceDialog({required this.invoice, required this.received});

  final Invoice invoice;
  final bool received;

  @override
  State<_DeleteInvoiceDialog> createState() => _DeleteInvoiceDialogState();
}

class _DeleteInvoiceDialogState extends State<_DeleteInvoiceDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reason.text.trim();
    if (widget.received && reason.isEmpty) {
      setState(() => _error = 'Alasan wajib diisi karena barang sudah diterima toko.');
      return;
    }
    Navigator.pop(context, reason);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Hapus transaksi?'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(
                'Nota ${widget.invoice.number} dan seluruh pembayarannya akan dihapus dari riwayat dan laporan. '
                'Stok barang akan dikembalikan jika transaksi belum dibatalkan. Tindakan ini tidak bisa dibatalkan.',
              ),
              if (widget.received)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Barang pesanan ini sudah diterima toko. Stok yang masuk ke POS kopi toko akan ditarik kembali, '
                    'dan pesanan di sisi toko menjadi "Dibatalkan" beserta alasan di bawah.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              TextField(
                key: const Key('delete-reason'),
                controller: _reason,
                autofocus: widget.received,
                maxLines: 2,
                onChanged: (_) => _error == null ? null : setState(() => _error = null),
                decoration: InputDecoration(
                  labelText: widget.received ? 'Alasan penghapusan *' : 'Alasan penghapusan (opsional)',
                  hintText: 'mis. Transaksi uji coba, salah input',
                  errorText: _error,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _submit, child: const Text('Hapus transaksi')),
      ],
    );
  }
}

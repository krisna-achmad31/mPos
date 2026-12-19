import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_layout.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/auth_providers.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/services/sale_calculator.dart';
import '../../sales_providers.dart';
import '../viewmodels/report_view_model.dart';
import '../sales_paths.dart';
import '../widgets/month_switcher.dart';
import '../widgets/delete_invoice_button.dart';

/// Filter riwayat nota.
enum InvoiceFilter {
  all('Semua'),
  unpaid('Belum lunas'),
  cash('Tunai'),
  transfer('Transfer'),
  qris('QRIS'),
  credit('Tempo');

  const InvoiceFilter(this.label);

  final String label;

  bool matches(Invoice inv) => switch (this) {
    all => true,
    unpaid => !inv.voided && inv.remaining > 0,
    cash => _paidWith(inv, PaymentMethod.cash),
    transfer => _paidWith(inv, PaymentMethod.transfer),
    qris => _paidWith(inv, PaymentMethod.qris),
    // Hanya tempo yang belum dibayar; setelah ditandai lunas pindah ke metode pelunasannya.
    credit => inv.isOpenCredit,
  };

  static bool _paidWith(Invoice inv, PaymentMethod m) => !inv.voided && !inv.isOpenCredit && inv.paymentMethod == m;
}

/// Saring nota berdasarkan rentang tanggal (inklusif, per hari) dan kata kunci nama toko / nomor nota.
List<Invoice> searchInvoices(List<Invoice> list, {DateTimeRange? range, String query = ''}) {
  final q = query.trim().toLowerCase();
  final from = range == null ? null : DateTime(range.start.year, range.start.month, range.start.day);
  final to = range == null ? null : DateTime(range.end.year, range.end.month, range.end.day + 1);
  return [
    for (final inv in list)
      if ((from == null || !inv.createdAt.isBefore(from)) &&
          (to == null || inv.createdAt.isBefore(to)) &&
          (q.isEmpty || inv.customerName.toLowerCase().contains(q) || inv.number.toLowerCase().contains(q)))
        inv,
  ];
}

String formatDateRange(DateTimeRange r) {
  final sameDay = r.start.year == r.end.year && r.start.month == r.end.month && r.start.day == r.end.day;
  return sameDay ? formatDate(r.start) : '${formatDate(r.start)} – ${formatDate(r.end)}';
}

/// Riwayat nota. Owner: per bulan. Customer: semua notanya. Bisa difilter per metode bayar / tempo.
class InvoicesView extends ConsumerStatefulWidget {
  const InvoicesView({super.key});

  @override
  ConsumerState<InvoicesView> createState() => _InvoicesViewState();
}

class _InvoicesViewState extends ConsumerState<InvoicesView> {
  var _filter = InvoiceFilter.all;
  DateTimeRange? _range;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final month = ref.read(reportMonthProvider);
    final monthEnd = DateTime(month.year, month.month + 1, 0);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range ?? DateTimeRange(start: month, end: monthEnd.isAfter(now) ? now : monthEnd),
      helpText: 'Pilih rentang tanggal nota',
      saveText: 'Terapkan',
    );
    if (picked != null) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final month = ref.watch(reportMonthProvider);
    final isSpv = user.role == UserRole.spv;
    // SPV (kasir) hanya melihat nota hari ini.
    final today = DateUtils.dateOnly(DateTime.now());
    final range = isSpv ? DateTimeRange(start: today, end: today) : _range;
    final invoices = isSpv || (user.isOwner && range != null)
        ? ref.watch(invoicesInRangeProvider(range!))
        : user.isOwner
        ? ref.watch(invoicesInMonthProvider(month))
        : ref.watch(myInvoicesProvider);
    final base = salesBasePath(user.role);
    final canSearch = user.isOwner || isSpv;

    return PageScaffold(
      title: isSpv ? 'Nota hari ini' : 'Riwayat nota',
      subtitle: isSpv
          ? 'Nota ${formatDate(today)}. Buka nota untuk cetak ulang struk.'
          : user.isOwner
          ? 'Pantau transaksi, pembayaran, dan jatuh tempo.'
          : 'Semua nota belanjamu tersimpan di sini.',
      // Rentang tanggal menggantikan pilihan bulan selama aktif.
      appBarActions: user.isOwner && range == null ? const [MonthSwitcher()] : const [],
      scrollable: false,
      child: AsyncValueView(
        value: invoices,
        data: (fetched) {
          final all = searchInvoices(fetched, range: range, query: canSearch ? _search.text : '');
          final list = all.where(_filter.matches).toList();
          // Tempo: yang paling dekat jatuh tempo di atas.
          if (_filter == InvoiceFilter.credit) {
            list.sort((a, b) => (a.dueDate ?? DateTime(9999)).compareTo(b.dueDate ?? DateTime(9999)));
          }
          final now = DateTime.now();
          final chips = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                for (final f in InvoiceFilter.values)
                  ChoiceChip(
                    label: Text(f == InvoiceFilter.all ? f.label : '${f.label} (${all.where(f.matches).length})'),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
          );

          final searching = (!isSpv && range != null) || _search.text.trim().isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FilterBar(
                search: canSearch ? _search : null,
                range: range,
                showRange: !isSpv,
                onSearchChanged: () => setState(() {}),
                onPickRange: _pickRange,
                onClearRange: () => setState(() => _range = null),
              ),
              const SizedBox(height: AppSpacing.md),
              chips,
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: list.isEmpty
                    ? EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: searching ? 'Nota tidak ditemukan' : 'Belum ada nota',
                        message: searching
                            ? 'Coba ubah nama toko atau rentang tanggal.'
                            : 'Tidak ada nota yang cocok dengan filter ini.',
                      )
                    : _InvoiceList(list: list, base: base, now: now),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Baris filter: cari nama toko / nomor nota (owner) dan rentang tanggal.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.search,
    required this.range,
    required this.onSearchChanged,
    required this.onPickRange,
    required this.onClearRange,
    this.showRange = true,
  });

  final bool showRange;

  final TextEditingController? search;
  final DateTimeRange? range;
  final VoidCallback onSearchChanged;
  final VoidCallback onPickRange;
  final VoidCallback onClearRange;

  @override
  Widget build(BuildContext context) {
    final phone = context.deviceClass == DeviceClass.phone;
    final controller = search;
    final field = controller == null
        ? null
        : TextField(
            key: const Key('invoice-search'),
            controller: controller,
            onChanged: (_) => onSearchChanged(),
            decoration: InputDecoration(
              hintText: 'Cari nama toko atau nomor nota',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        controller.clear();
                        onSearchChanged();
                      },
                    ),
            ),
          );
    final r = range;
    final rangeButton = r == null
        ? OutlinedButton.icon(
            key: const Key('invoice-range'),
            onPressed: onPickRange,
            icon: const Icon(Icons.date_range, size: 18),
            label: const Text('Rentang tanggal'),
          )
        : InputChip(
            key: const Key('invoice-range'),
            avatar: const Icon(Icons.date_range, size: 18),
            label: Text(formatDateRange(r)),
            onPressed: onPickRange,
            onDeleted: onClearRange,
            deleteButtonTooltipMessage: 'Hapus rentang tanggal',
          );

    if (!showRange) {
      if (field == null) return const SizedBox.shrink();
      return phone
          ? field
          : Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: field),
            );
    }
    if (field == null) return Align(alignment: Alignment.centerLeft, child: rangeButton);
    if (phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [field, rangeButton],
      );
    }
    return Row(
      spacing: AppSpacing.md,
      children: [
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: field),
        rangeButton,
      ],
    );
  }
}

String _statusLabel(Invoice inv, DateTime now) {
  if (inv.voided) return 'Batal';
  if (inv.isOpenCredit) {
    final due = inv.dueDate;
    if (due == null) return 'Tempo';
    return '${inv.isOverdue(now) ? 'Lewat tempo' : 'Tempo'} · ${formatDate(due)}';
  }
  final method = inv.paymentStatus == PaymentStatus.paid ? inv.paymentMethod?.label : null;
  return method == null ? inv.paymentStatus.label : '${inv.paymentStatus.label} · $method';
}

BadgeTone _statusTone(Invoice inv, DateTime now) {
  if (inv.voided) return BadgeTone.danger;
  if (inv.isOpenCredit) return inv.isOverdue(now) ? BadgeTone.danger : BadgeTone.warning;
  return switch (inv.paymentStatus) {
    PaymentStatus.paid => BadgeTone.success,
    PaymentStatus.partial => BadgeTone.warning,
    PaymentStatus.unpaid => BadgeTone.danger,
  };
}

StatusBadge _statusBadge(Invoice inv, DateTime now) => StatusBadge(_statusLabel(inv, now), tone: _statusTone(inv, now));

class _InvoiceList extends StatelessWidget {
  const _InvoiceList({required this.list, required this.base, required this.now});

  final List<Invoice> list;
  final String base;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    if (context.deviceClass == DeviceClass.phone) {
      return ListView.separated(
        itemCount: list.length,
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, i) => _InvoiceCard(
          invoice: list[i],
          now: now,
          onTap: () => context.go('$base/invoices/${list[i].id}'),
        ),
      );
    }

    return SingleChildScrollView(
      child: AppDataTable(
        columns: const ['Nomor nota', 'Pelanggan', 'Tanggal', 'Total', 'Status'],
        flex: const [3, 3, 2, 2, 2],
        onTap: (i) => context.go('$base/invoices/${list[i].id}'),
        emptyLabel: 'Belum ada nota',
        rows: [
          for (final inv in list)
            [
              Text(inv.number, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                inv.customerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(formatDate(inv.createdAt), style: Theme.of(context).textTheme.bodySmall),
              Text(formatRupiah(inv.totals.total), style: const TextStyle(fontWeight: FontWeight.w600)),
              Align(alignment: Alignment.centerLeft, child: _statusBadge(inv, now)),
            ],
        ],
      ),
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({required this.invoice, required this.now, required this.onTap});

  final Invoice invoice;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: tokens.line),
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Row(
                spacing: AppSpacing.sm,
                children: [
                  Expanded(
                    child: Text(
                      invoice.number,
                      style: theme.textTheme.titleSmall?.copyWith(color: tokens.ink),
                    ),
                  ),
                  _statusBadge(invoice, now),
                ],
              ),
              Text(
                '${invoice.customerName} · ${formatDateTime(invoice.createdAt)} · '
                '${invoice.source == InvoiceSource.pos ? 'Kasir' : 'Pesanan online'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Text(
                    formatRupiah(invoice.totals.total),
                    style: theme.textTheme.titleMedium?.copyWith(color: tokens.ink),
                  ),
                  const Spacer(),
                  DeleteInvoiceButton(invoice: invoice),
                  Icon(Icons.chevron_right, size: 20, color: tokens.muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

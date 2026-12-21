import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_layout.dart';
import '../../../sales/domain/services/product_buyers.dart';
import '../../../sales/presentation/viewmodels/report_view_model.dart';

/// Periode daftar toko pembeli.
enum BuyerPeriod {
  month1('30 hari', 30),
  month3('3 bulan', 91),
  month12('12 bulan', 365);

  const BuyerPeriod(this.label, this.days);

  final String label;
  final int days;

  DateTimeRange rangeUntil(DateTime now) {
    final end = DateTime(now.year, now.month, now.day);
    return DateTimeRange(start: DateTime(end.year, end.month, end.day - days + 1), end: end);
  }
}

/// Daftar toko yang membeli produk ini, dihitung dari nota pada periode terpilih.
class ProductBuyersSection extends ConsumerStatefulWidget {
  const ProductBuyersSection({super.key, required this.productId, required this.unit});

  final String productId;
  final String unit;

  @override
  ConsumerState<ProductBuyersSection> createState() => _ProductBuyersSectionState();
}

class _ProductBuyersSectionState extends ConsumerState<ProductBuyersSection> {
  var _period = BuyerPeriod.month3;
  late final _now = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final invoices = ref.watch(invoicesInRangeProvider(_period.rangeUntil(_now)));
    final buyers = invoices.whenData((list) => productBuyers(list, widget.productId));

    return SectionCard(
      title: 'Toko pembeli',
      subtitle: 'Toko yang membeli produk ini, dari nota kasir dan pesanan online (nota batal tidak dihitung).',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final p in BuyerPeriod.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: _period == p,
                  onSelected: (_) => setState(() => _period = p),
                ),
            ],
          ),
          switch (buyers) {
            AsyncData(value: final list) when list.isEmpty => Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'Belum ada toko yang membeli produk ini dalam ${_period.label} terakhir.',
                style: theme.textTheme.bodySmall?.copyWith(color: tokens.muted),
              ),
            ),
            AsyncData(value: final list) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${list.length} toko · ${list.fold(0, (s, b) => s + b.qty)} ${widget.unit} · '
                  '${formatRupiah(list.fold(0, (s, b) => s + b.total))}',
                  style: theme.textTheme.labelLarge?.copyWith(color: tokens.ink),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final b in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: CircleAvatar(
                      radius: 16,
                      child: Text(b.name.characters.first.toUpperCase()),
                    ),
                    title: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${b.invoiceCount} nota · terakhir ${formatDate(b.lastPurchase)}'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${b.qty} ${widget.unit}',
                          style: theme.textTheme.titleSmall?.copyWith(color: tokens.ink),
                        ),
                        Text(formatRupiah(b.total), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
              ],
            ),
            AsyncError() => Text(
              'Daftar toko pembeli belum bisa dimuat. Cek koneksi internet.',
              style: TextStyle(color: theme.colorScheme.error),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            ),
          },
        ],
      ),
    );
  }
}

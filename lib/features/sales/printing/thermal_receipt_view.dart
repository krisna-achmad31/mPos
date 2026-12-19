import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../core/widgets/app_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../auth/auth_providers.dart';
import '../presentation/sales_paths.dart';
import '../../cafe/printing/receipt_layout.dart';
import '../../cafe/printing/receipt_printer.dart';
import '../../settings/domain/store_settings.dart';
import '../../settings/settings_providers.dart';
import '../domain/entities/invoice.dart';
import '../sales_providers.dart';
import 'printer_settings_view.dart';
import 'printer_status.dart';
import 'thermal_print_view_model.dart';
import 'thermal_printer_settings.dart';

/// Pratinjau struk thermal (58 / 80 mm) sebelum dicetak. Isinya baris yang sama
/// persis dengan yang dikirim ke printer, jadi yang terlihat = yang tercetak.
class ThermalReceiptView extends ConsumerWidget {
  const ThermalReceiptView({super.key, required this.invoiceId});

  final String invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final printer = ref.watch(thermalPrinterSettingsProvider).value ?? const ThermalPrinterSettings();
    final store = ref.watch(storeSettingsProvider).value ?? const StoreSettings();
    final distributorName = ref.watch(currentDistributorProvider).value?.name ?? '';
    final storeName = store.storeName.trim().isNotEmpty ? store.storeName.trim() : distributorName;
    final base = salesBasePath(ref.watch(currentUserProvider).role);
    return PageScaffold(
      leading: BackButton(onPressed: () => context.go('$base/invoices/$invoiceId')),
      title: 'Cetak struk',
      subtitle: 'Periksa pratinjau dulu, lalu cetak ke printer thermal ${printer.paperWidth} mm.',
      breadcrumb: '/  Riwayat nota / Struk',
      scrollable: false,
      child: AsyncValueView(
        value: ref.watch(invoiceProvider(invoiceId)),
        data: (Invoice? invoice) {
          if (invoice == null) {
            return const EmptyState(icon: Icons.receipt_long_outlined, message: 'Nota tidak ditemukan');
          }
          final lines = ReceiptLayout.build(
            invoice: invoice,
            store: store,
            width: printer.charsPerLine,
            fallbackName: storeName.isEmpty ? 'Struk' : storeName,
          );
          final preview = _ReceiptPreview(lines: lines, paperWidth: printer.paperWidth, invoice: invoice);
          final panel = _PrinterPanel(
            settings: printer,
            storeName: storeName,
            onPrint: () async {
              final vm = ref.read(thermalPrintViewModelProvider.notifier);
              final ok = await vm.printLines(lines, name: invoice.number);
              if (context.mounted) {
                showMessage(context, ok ? 'Struk dikirim ke printer' : vm.errorText, isError: !ok);
              }
            },
          );
          return LayoutBuilder(
            builder: (context, c) => c.maxWidth >= 760
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.lg,
                    children: [
                      Expanded(child: preview),
                      SizedBox(width: 360, child: SingleChildScrollView(child: panel)),
                    ],
                  )
                : Column(
                    spacing: AppSpacing.md,
                    children: [
                      Expanded(child: preview),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: c.maxHeight * 0.45),
                        child: SingleChildScrollView(child: panel),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _ReceiptPreview extends StatelessWidget {
  const _ReceiptPreview({required this.lines, required this.paperWidth, required this.invoice});

  final List<ReceiptLine> lines;
  final int paperWidth;
  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    return PdfPreview(
      key: ValueKey(Object.hash(paperWidth, Object.hashAll(lines.map((l) => '${l.text}|${l.bold}|${l.large}')))),
      build: (_) => ReceiptPrinter.buildPdf(lines, paperWidth),
      initialPageFormat: ReceiptPrinter.format(paperWidth),
      useActions: false,
      canChangePageFormat: false,
      canChangeOrientation: false,
      canDebug: false,
      // Lebar kertas di layar mengikuti perbandingan 58 / 80 mm.
      maxPageWidth: paperWidth >= 80 ? 380 : 280,
      pdfFileName: 'struk-${invoice.number}.pdf',
      onError: (context, error) => Center(child: Text('Pratinjau gagal ditampilkan: $error')),
    );
  }
}

class _PrinterPanel extends ConsumerWidget {
  const _PrinterPanel({required this.settings, required this.storeName, required this.onPrint});

  final ThermalPrinterSettings settings;
  final String storeName;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(thermalPrintViewModelProvider).isLoading;
    final status = printerStatusOf(ref, settings);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        PrinterStatusCard(settings: settings, compact: true),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 58, label: Text('58 mm')),
            ButtonSegment(value: 80, label: Text('80 mm')),
          ],
          selected: {settings.paperWidth},
          onSelectionChanged: (v) =>
              ref.read(thermalPrinterSettingsProvider.notifier).save(settings.copyWith(paperWidth: v.first)),
        ),
        FilledButton.icon(
          onPressed: busy ? null : onPrint,
          icon: busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.print),
          label: Text(status.readiness == PrinterReadiness.ready ? 'Cetak ke ${status.title}' : 'Cetak struk'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('${salesBasePath(ref.read(currentUserProvider).role)}/printer'),
          icon: const Icon(Icons.settings_outlined),
          label: const Text('Atur & tes printer'),
        ),
      ],
    );
  }
}

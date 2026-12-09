import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_layout.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_badge.dart';
import '../../auth/auth_providers.dart';
import '../../cafe/printing/bluetooth_printer.dart';
import '../../settings/settings_providers.dart';
import 'printer_status.dart';
import 'rawbt_launcher.dart';
import 'thermal_print_view_model.dart';
import 'thermal_printer_settings.dart';

/// Halaman Printer struk: pilih cara menyambung, pastikan printer tersambung, dan cetak struk uji.
class PrinterSettingsView extends ConsumerWidget {
  const PrinterSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(thermalPrinterSettingsProvider).value ?? const ThermalPrinterSettings();
    return PageScaffold(
      title: 'Printer struk',
      subtitle: 'Sambungkan printer thermal dan pastikan bisa mencetak. Pengaturan disimpan di perangkat ini.',
      breadcrumb: '/  Printer struk',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.lg,
        children: [
          PrinterStatusCard(settings: settings),
          if (kIsWeb) _ModeCard(settings: settings),
          _PaperCard(settings: settings),
        ],
      ),
    );
  }
}

void _save(WidgetRef ref, ThermalPrinterSettings s) => ref.read(thermalPrinterSettingsProvider.notifier).save(s);

String _storeName(WidgetRef ref) {
  final store = ref.read(storeSettingsProvider).value?.storeName.trim() ?? '';
  if (store.isNotEmpty) return store;
  final d = ref.read(currentDistributorProvider).value?.name ?? '';
  return d.isEmpty ? 'Tes printer' : d;
}

/// Status sambungan + tombol sambungkan / pilih / tes. Dipakai juga di halaman struk.
class PrinterStatusCard extends ConsumerWidget {
  const PrinterStatusCard({super.key, required this.settings, this.compact = false});

  final ThermalPrinterSettings settings;

  /// Versi ringkas di halaman struk (tanpa panduan).
  final bool compact;

  Future<void> _connect(BuildContext context, WidgetRef ref) async {
    final vm = ref.read(thermalPrintViewModelProvider.notifier);
    final name = await vm.connectWebBluetooth();
    if (context.mounted) {
      showMessage(context, name != null ? 'Tersambung ke $name' : vm.errorText, isError: name == null);
    }
  }

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final vm = ref.read(thermalPrintViewModelProvider.notifier);
    final devices = await vm.pairedDevices();
    if (!context.mounted) return;
    if (devices.isEmpty) {
      final error = vm.errorText;
      showMessage(
        context,
        error.isNotEmpty ? error : 'Belum ada printer terpasang. Pasangkan (pair) printer di pengaturan Bluetooth HP dulu.',
        isError: true,
      );
      return;
    }
    final picked = await showDialog<PrinterDevice>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Pilih printer'),
        children: [
          for (final d in devices)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, d),
              child: ListTile(leading: const Icon(Icons.print), title: Text(d.name), subtitle: Text(d.address)),
            ),
        ],
      ),
    );
    if (picked != null) _save(ref, settings.copyWith(printerName: picked.name, printerAddress: picked.address));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final status = printerStatusOf(ref, settings);
    final busy = ref.watch(thermalPrintViewModelProvider).isLoading;
    final nativeBluetooth = !kIsWeb && ref.watch(thermalPrinterProvider).bluetoothSupported;
    final webBluetooth = kIsWeb && settings.webConnection == WebPrinterConnection.bluetooth;
    final bleSupported = ref.watch(webBluetoothPrinterProvider).supported;
    final bleConnected = ref.watch(webBluetoothStatusProvider).value != null;

    final (icon, color, badge, tone) = switch (status.readiness) {
      PrinterReadiness.ready => (Icons.check_circle, tokens.success, 'Siap', BadgeTone.success),
      PrinterReadiness.info => (Icons.info_outline, tokens.muted, 'Info', BadgeTone.neutral),
      PrinterReadiness.notReady => (Icons.error_outline, tokens.danger, 'Belum siap', BadgeTone.danger),
    };

    return SectionCard(
      title: compact ? 'Printer' : 'Status printer',
      subtitle: compact ? null : kIsWeb ? 'Cara kirim: ${settings.webConnection.label}' : 'Printer Bluetooth aplikasi',
      trailing: StatusBadge(badge, tone: tone),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.md,
            children: [
              Icon(icon, color: color, size: compact ? 24 : 32),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(status.title, style: theme.textTheme.titleSmall),
                    Text(status.detail, style: theme.textTheme.bodySmall?.copyWith(color: tokens.muted)),
                  ],
                ),
              ),
            ],
          ),
          if (webBluetooth && bleSupported)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.tonalIcon(
                  onPressed: busy ? null : () => _connect(context, ref),
                  icon: const Icon(Icons.bluetooth_searching),
                  label: Text(bleConnected ? 'Ganti printer' : 'Sambungkan printer'),
                ),
                if (bleConnected)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => ref.read(thermalPrintViewModelProvider.notifier).disconnectWebBluetooth(),
                    icon: const Icon(Icons.link_off),
                    label: const Text('Putuskan'),
                  ),
              ],
            ),
          if (nativeBluetooth)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.tonalIcon(
                  onPressed: busy ? null : () => _choose(context, ref),
                  icon: const Icon(Icons.bluetooth),
                  label: Text(settings.hasBluetoothPrinter ? 'Ganti printer' : 'Pilih printer'),
                ),
                if (settings.hasBluetoothPrinter)
                  OutlinedButton.icon(
                    onPressed: () => _save(ref, settings.copyWith(printerName: '', printerAddress: '')),
                    icon: const Icon(Icons.link_off),
                    label: const Text('Lupakan'),
                  ),
              ],
            ),
          if (!compact)
            OutlinedButton.icon(
              onPressed: busy
                  ? null
                  : () async {
                      final vm = ref.read(thermalPrintViewModelProvider.notifier);
                      final ok = await vm.printTest(_storeName(ref));
                      if (context.mounted) showMessage(context, ok ? 'Struk uji dikirim' : vm.errorText, isError: !ok);
                    },
              icon: const Icon(Icons.print_outlined),
              label: const Text('Cetak struk uji'),
            ),
        ],
      ),
    );
  }
}

/// Pilihan cara mengirim struk dari browser, dengan panduan singkat masing-masing.
class _ModeCard extends ConsumerWidget {
  const _ModeCard({required this.settings});

  final ThermalPrinterSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final muted = theme.textTheme.bodySmall?.copyWith(color: tokens.muted);
    Widget steps(List<String> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            for (final (i, t) in items.indexed) Text('${i + 1}. $t', style: theme.textTheme.bodySmall),
          ],
        );
    return SectionCard(
      title: 'Cara menyambung',
      subtitle: 'Pilih sesuai perangkat yang dipakai untuk Kasir.',
      child: RadioGroup<WebPrinterConnection>(
        groupValue: settings.webConnection,
        onChanged: (v) => v == null ? null : _save(ref, settings.copyWith(webConnection: v)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            if (isIosBrowser)
              Text(
                'Browser di iPhone / iPad tidak bisa menyambung ke printer Bluetooth. Gunakan HP Android, '
                'atau komputer dengan kabel USB.',
                style: theme.textTheme.bodySmall?.copyWith(color: tokens.danger),
              ),
            RadioListTile(
              contentPadding: EdgeInsets.zero,
              value: WebPrinterConnection.bluetooth,
              title: const Text('Bluetooth langsung dari Chrome'),
              subtitle: Text('HP Android dengan Google Chrome. Hanya untuk printer yang mendukung Bluetooth LE.', style: muted),
            ),
            if (settings.webConnection == WebPrinterConnection.bluetooth)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xl),
                child: steps([
                  'Nyalakan printer, Bluetooth, dan Lokasi di HP.',
                  'Tekan "Sambungkan printer" di atas, pilih nama printer (mis. BP-ECO80D), lalu Sambungkan.',
                  'Status berubah jadi Siap: tekan "Cetak struk uji".',
                  'Bila printer tidak muncul atau muncul pesan "hanya Bluetooth klasik", pakai Aplikasi RawBT.',
                  'Setelah halaman dimuat ulang, sambungan perlu dipilih lagi (otomatis saat menekan Cetak).',
                ]),
              ),
            RadioListTile(
              contentPadding: EdgeInsets.zero,
              value: WebPrinterConnection.rawbt,
              title: const Text('Aplikasi RawBT (Android)'),
              subtitle: Text('Untuk printer Bluetooth klasik. Struk dikirim ke aplikasi RawBT lalu ke printer.', style: muted),
            ),
            if (settings.webConnection == WebPrinterConnection.rawbt)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.sm,
                  children: [
                    steps([
                      'Pasangkan (pair) printer di pengaturan Bluetooth HP.',
                      'Pasang aplikasi "RawBT Print Service" dari Play Store.',
                      'Di RawBT: Pengaturan > Connection method Bluetooth > pilih printer > tes cetak.',
                      'Kembali ke sini, tekan "Cetak struk uji". Chrome akan membuka RawBT dan struk keluar.',
                    ]),
                    SelectableText(RawBt.playStoreUrl, style: muted),
                  ],
                ),
              ),
            RadioListTile(
              contentPadding: EdgeInsets.zero,
              value: WebPrinterConnection.dialog,
              title: const Text('Dialog cetak (komputer + USB)'),
              subtitle: Text(
                'Sambungkan printer dengan kabel USB dan pasang drivernya. Di dialog cetak pilih printer, '
                'kertas ${settings.paperWidth} mm, margin "Tidak ada".',
                style: muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperCard extends ConsumerWidget {
  const _PaperCard({required this.settings});

  final ThermalPrinterSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Kertas & struk',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 58, label: Text('58 mm')),
              ButtonSegment(value: 80, label: Text('80 mm')),
            ],
            selected: {settings.paperWidth},
            onSelectionChanged: (v) => _save(ref, settings.copyWith(paperWidth: v.first)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Buka pratinjau struk setelah transaksi Kasir'),
            value: settings.openAfterCheckout,
            onChanged: (v) => _save(ref, settings.copyWith(openAfterCheckout: v)),
          ),
        ],
      ),
    );
  }
}

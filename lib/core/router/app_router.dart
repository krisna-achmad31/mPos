import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_providers.dart';
import '../config/app_config.dart';
import '../../features/auth/domain/entities/app_user.dart';
import '../../features/auth/domain/entities/user_role.dart';
import '../../features/auth/presentation/viewmodels/auth_view_model.dart';
import '../../features/auth/presentation/views/login_view.dart';
import '../../features/auth/presentation/views/register_view.dart';
import '../../features/auth/presentation/views/role_picker_view.dart';
import '../../features/auth/presentation/views/users_view.dart';
import '../../features/cafe/presentation/views/cafe_access_view.dart';
import '../../features/cafe/presentation/views/cafe_dashboard_view.dart';
import '../../features/cafe/presentation/views/cafe_pos_view.dart';
import '../../features/cafe/presentation/views/cafe_receipts_view.dart';
import '../../features/cafe/presentation/views/cafe_settings_view.dart';
import '../../features/cafe/presentation/views/ingredients_view.dart';
import '../../features/cafe/presentation/views/menu_form_view.dart';
import '../../features/cafe/presentation/views/menu_list_view.dart';
import '../../features/cafe/presentation/views/premium_codes_view.dart';
import '../../features/catalog/presentation/views/cart_view.dart';
import '../../features/catalog/presentation/views/catalog_view.dart';
import '../../features/catalog/presentation/views/my_spending_view.dart';
import '../../features/dashboard/dashboard_view.dart';
import '../../features/expenses/presentation/expenses_view.dart';
import '../../features/pricing/presentation/views/discounts_view.dart';
import '../../features/products/presentation/views/product_form_view.dart';
import '../../features/products/presentation/views/product_list_view.dart';
import '../../features/reports/presentation/views/reports_view.dart';
import '../../features/sales/presentation/views/invoice_view.dart';
import '../../features/sales/presentation/views/invoices_view.dart';
import '../../features/sales/printing/printer_settings_view.dart';
import '../../features/sales/printing/thermal_receipt_view.dart';
import '../../features/sales/presentation/views/order_detail_view.dart';
import '../../features/sales/presentation/views/orders_view.dart';
import '../../features/sales/presentation/views/pos_view.dart';
import '../../features/settings/presentation/settings_view.dart';
import '../../features/backup/presentation/views/backup_view.dart';
import '../../features/stock/presentation/views/change_requests_view.dart';
import '../../features/stock/presentation/views/stock_in_view.dart';
import '../../features/store/presentation/banners_view.dart';
import '../../features/store/presentation/chat_views.dart';
import '../../features/store/presentation/requests_view.dart';
import '../../features/store/presentation/store_accounts_view.dart';
import 'app_shell.dart';

String homeFor(UserRole role) => switch (role) {
      UserRole.owner => '/owner',
      UserRole.spv => '/spv',
      UserRole.customer => '/shop',
      UserRole.cafeOwner => '/cafe',
      UserRole.cashier => '/cafe/pos',
    };

/// Area URL yang boleh dibuka tiap role.
bool canAccess(UserRole role, String location) => switch (role) {
      UserRole.owner => location.startsWith('/owner'),
      UserRole.spv => location.startsWith('/spv'),
      UserRole.customer => location.startsWith('/shop'),
      UserRole.cafeOwner => location.startsWith('/cafe'),
      // Kasir: hanya kasir dan riwayat struk.
      UserRole.cashier => location.startsWith('/cafe/pos') || location.startsWith('/cafe/receipts'),
    };

/// Keputusan redirect murni, terpisah dari GoRouter agar mudah dites.
String? resolveRedirect(AsyncValue<AppUser?> auth, String location) {
  const publicPages = {'/login', '/register'};
  if (auth.isLoading && !auth.hasValue) return location == '/splash' ? null : '/splash';

  final user = auth.value;
  if (user == null) return publicPages.contains(location) ? null : '/login';
  if (!user.active) return location == '/inactive' ? null : '/inactive';

  final home = homeFor(user.role);
  if (publicPages.contains(location) || location == '/splash' || location == '/inactive') return home;
  return canAccess(user.role, location) ? null : home;
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ValueNotifier<AsyncValue<AppUser?>>(const AsyncLoading());
  // Sesi efektif: ikut berubah saat Customer masuk / keluar POS kopi.
  ref.listen(sessionProvider, (_, next) => auth.value = next, fireImmediately: true);
  ref.onDispose(auth.dispose);

  ShellRoute shell(List<RouteBase> routes) => ShellRoute(
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: routes,
      );

  GoRoute page(String path, Widget Function(GoRouterState state) build) =>
      GoRoute(path: path, pageBuilder: (context, state) => NoTransitionPage(child: build(state)));

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) => resolveRedirect(auth.value, state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator()))),
      GoRoute(
        path: '/login',
        builder: (_, _) => AppConfig.demoMode ? const RolePickerView() : const LoginView(),
      ),
      GoRoute(path: '/register', builder: (_, _) => const RegisterView()),
      GoRoute(path: '/inactive', builder: (_, _) => const _InactiveView()),
      shell([
        page('/owner', (_) => const DashboardView()),
        page('/owner/pos', (_) => const PosView()),
        page('/owner/orders', (_) => const OrdersView()),
        page('/owner/orders/:id', (s) => OrderDetailView(orderId: s.pathParameters['id']!)),
        page('/owner/invoices', (_) => const InvoicesView()),
        page('/owner/invoices/:id', (s) => InvoiceView(invoiceId: s.pathParameters['id']!)),
        page('/owner/invoices/:id/struk', (s) => ThermalReceiptView(invoiceId: s.pathParameters['id']!)),
        page('/owner/products', (_) => const ProductListView()),
        page('/owner/products/new', (_) => const ProductFormView()),
        page('/owner/products/new-bundle', (_) => const ProductFormView(bundle: true)),
        page('/owner/products/:id', (s) => ProductFormView(productId: s.pathParameters['id'])),
        page('/owner/stock-in', (_) => const StockInView()),
        page('/owner/approvals', (_) => const ChangeRequestsView()),
        page('/owner/discounts', (_) => const DiscountsView()),
        page('/owner/expenses', (_) => const ExpensesView()),
        page('/owner/reports', (_) => const ReportsView()),
        page('/owner/users', (_) => const UsersView()),
        page('/owner/premium', (_) => const PremiumCodesView()),
        page('/owner/settings', (_) => const SettingsView()),
        page('/owner/backup', (_) => const BackupView()),
        page('/owner/printer', (_) => const PrinterSettingsView()),
        page('/owner/stores', (_) => const StoreAccountsView()),
        page('/owner/banners', (_) => const BannersView()),
        page('/owner/requests', (_) => const RequestsView()),
        page('/owner/chats', (_) => const ChatListView()),
        page('/owner/chats/:id', (s) => ChatThreadView(customerId: s.pathParameters['id']!)),
      ]),
      shell([
        // SPV = kasir: input penjualan, riwayat nota (lihat & cetak ulang), dan printer struk.
        page('/spv', (_) => const PosView()),
        page('/spv/invoices', (_) => const InvoicesView()),
        page('/spv/invoices/:id', (s) => InvoiceView(invoiceId: s.pathParameters['id']!)),
        page('/spv/invoices/:id/struk', (s) => ThermalReceiptView(invoiceId: s.pathParameters['id']!)),
        page('/spv/printer', (_) => const PrinterSettingsView()),
      ]),
      shell([
        page('/shop', (_) => const CatalogView()),
        page('/shop/cart', (_) => const CartView()),
        page('/shop/orders', (_) => const OrdersView()),
        page('/shop/orders/:id', (s) => OrderDetailView(orderId: s.pathParameters['id']!)),
        page('/shop/invoices', (_) => const InvoicesView()),
        page('/shop/invoices/:id', (s) => InvoiceView(invoiceId: s.pathParameters['id']!)),
        page('/shop/spending', (_) => const MySpendingView()),
        page('/shop/cafe', (_) => const CafeAccessView()),
        page('/shop/requests', (_) => const RequestsView()),
        page('/shop/chat', (_) => const MyChatView()),
      ]),
      shell([
        page('/cafe', (_) => const CafeDashboardView()),
        page('/cafe/pos', (_) => const CafePosView()),
        page('/cafe/receipts', (_) => const CafeReceiptsView()),
        page('/cafe/receipts/:id', (s) => CafeReceiptView(invoiceId: s.pathParameters['id']!)),
        page('/cafe/menu', (_) => const MenuListView()),
        page('/cafe/menu/new', (_) => const MenuFormView()),
        page('/cafe/menu/:id', (s) => MenuFormView(menuId: s.pathParameters['id'])),
        page('/cafe/stock', (_) => const IngredientsView()),
        page('/cafe/expenses', (_) => const ExpensesView()),
        page('/cafe/reports', (_) => const ReportsView()),
        page('/cafe/settings', (_) => const CafeSettingsView()),
      ]),
    ],
  );
});

class _InactiveView extends ConsumerWidget {
  const _InactiveView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const Text('Akun Anda belum aktif atau dinonaktifkan. Hubungi Owner.', textAlign: TextAlign.center),
              OutlinedButton(
                onPressed: () => ref.read(authViewModelProvider.notifier).signOut(),
                child: const Text('Keluar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

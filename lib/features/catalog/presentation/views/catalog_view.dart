import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/firebase/firebase_providers.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_layout.dart';
import '../../../../core/widgets/async_value_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/product_image_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/auth_providers.dart';
import '../../../pricing/domain/services/pricing_service.dart';
import '../../../pricing/pricing_providers.dart';
import '../../../products/domain/entities/product.dart';
import '../../../products/domain/services/bundle_rules.dart';
import '../../../products/presentation/viewmodels/product_view_models.dart';
import '../../../products/presentation/views/product_list_view.dart' show categoryIcon;
import '../../../products/product_providers.dart';
import '../../../store/domain/store_entities.dart';
import '../../../store/presentation/banner_carousel.dart';
import '../../../store/store_providers.dart';
import '../viewmodels/customer_cart_view_model.dart';

/// Katalog pelanggan (padanan frame `29 · Pelanggan / Katalog`,
/// `47 · Mobile / Katalog pelanggan`, `86 · Tablet / Katalog`).
class CatalogView extends ConsumerStatefulWidget {
  const CatalogView({super.key});

  @override
  ConsumerState<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends ConsumerState<CatalogView> {
  String? _category;
  String _query = '';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Banner dengan produk terkait: tampilkan produk itu di katalog.
  void _openBanner(StoreBanner banner, List<Product> products) {
    final product = products.where((p) => p.id == banner.productId).firstOrNull;
    if (product == null) return;
    _search.text = product.name;
    setState(() {
      _query = product.name;
      _category = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _query;
    final uid = ref.watch(currentUserProvider).uid;
    final cart = ref.watch(customerCartViewModelProvider(uid));
    final promos = ref.watch(catalogPromosProvider).value ?? const [];
    final now = ref.watch(clockProvider)();
    final categories = ref.watch(productCategoriesProvider);
    final isPhone = context.deviceClass == DeviceClass.phone;
    final banners = ref.watch(activeBannersProvider);
    final user = ref.watch(currentUserProvider);

    return PageScaffold(
      title: 'Halo, ${user.displayName}',
      subtitle: 'Pesan kebutuhan toko dari distributor Anda.',
      actions: [
        FilledButton.icon(
          onPressed: () => context.go('/shop/cart'),
          icon: const Icon(Icons.shopping_cart_outlined, size: 18),
          label: Text(cart.itemCount > 0 ? 'Keranjang · ${cart.itemCount} item' : 'Keranjang'),
        ),
      ],
      scrollable: false,
      child: AsyncValueView(
        value: ref.watch(activeProductsProvider),
        data: (all) {
          final products = all
              .where((p) => p.matches(query) && (_category == null || p.category == _category))
              .toList();
          return CustomScrollView(
            slivers: [
              if (banners.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                    child: BannerCarousel(banners: banners, onTap: (b) => _openBanner(b, all)),
                  ),
                ),
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _search,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Cari produk…',
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Hapus pencarian',
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _CategoryChips(
                      categories: categories,
                      selected: _category,
                      onSelected: (c) => setState(() => _category = c),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
              if (products.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.search_off,
                    message: 'Produk tidak ditemukan',
                    action: TextButton.icon(
                      onPressed: () => context.go('/shop/requests'),
                      icon: const Icon(Icons.add_comment_outlined, size: 18),
                      label: const Text('Request barang ini ke distributor'),
                    ),
                  ),
                )
              else
                SliverGrid.builder(
                  gridDelegate: isPhone
                      ? const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisExtent: 388,
                          crossAxisSpacing: AppSpacing.md,
                          mainAxisSpacing: AppSpacing.md,
                        )
                      : const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          mainAxisExtent: 388,
                          crossAxisSpacing: AppSpacing.md,
                          mainAxisSpacing: AppSpacing.md,
                        ),
                  itemCount: products.length,
                  itemBuilder: (context, i) => _ProductCard(
                    product: products[i].forCustomer(uid),
                    normalPrice: products[i].sellPrice,
                    promoPrice: PricingService.catalogPromoPrice(
                      products[i].forCustomer(uid),
                      promos,
                      now,
                      customerId: uid,
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
            ],
          );
        },
      ),
    );
  }
}

/// Baris chip filter kategori di bawah kolom pencarian.
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.categories, required this.selected, required this.onSelected});

  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          ChoiceChip(
            label: const Text('Semua produk'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final c in categories)
            ChoiceChip(label: Text(c), selected: selected == c, onSelected: (_) => onSelected(c)),
        ],
      ),
    );
  }
}

class _ProductCard extends ConsumerWidget {
  const _ProductCard({required this.product, required this.normalPrice, required this.promoPrice});

  final Product product;
  final int normalPrice;
  final int? promoPrice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final text = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final out = product.isOutOfStock;
    final limited = product.trackStock && product.stock <= product.minStock;
    final normal = BundleRules.normalPrice(product.bundleItems);
    final saving = product.isBundle ? normal - product.sellPrice : 0;
    final finalPrice = promoPrice ?? product.sellPrice;
    final referencePrice = product.isBundle && normal > normalPrice ? normal : normalPrice;

    return Material(
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Stack(
              children: [
                SizedBox(
                  height: 112,
                  width: double.infinity,
                  child: ProductImageView(
                    imageBase64: product.imageBase64,
                    fallbackIcon: product.isBundle ? Icons.redeem_outlined : categoryIcon(product.category),
                    borderRadius: AppRadius.control,
                  ),
                ),
                if (product.isBundle)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: StatusBadge(
                      saving > 0 ? 'Hemat ${formatRupiah(saving)}' : 'Bundling',
                      tone: BadgeTone.info,
                      icon: Icons.redeem,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                  Text(
                    product.isBundle ? 'Isi: ${BundleRules.contentsLabel(product.bundleItems)}' : 'per ${product.unit}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                  if (referencePrice > finalPrice) ...[
                    Text(
                      formatRupiah(referencePrice),
                      style: text.bodySmall?.copyWith(color: tokens.muted, decoration: TextDecoration.lineThrough),
                    ),
                    Text(formatRupiah(finalPrice), style: text.titleMedium?.copyWith(color: primary)),
                  ] else
                    Text(formatRupiah(finalPrice), style: text.titleMedium),
                  if (product.hasWholesale)
                    Text(
                      'Grosir ≥${product.wholesaleMinQty}: ${formatRupiah(product.wholesalePrice)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  Text(
                    out ? 'Habis' : (limited ? 'Stok terbatas' : 'Tersedia'),
                    style: text.bodySmall?.copyWith(
                      color: out ? tokens.danger : (limited ? tokens.warning : tokens.muted),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final pack in product.packsBySize.reversed.take(2))
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                          ),
                          onPressed: out ? null : () => _add(context, ref, qty: pack.contents),
                          child: Text('+${pack.name}'),
                        ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                        onPressed: out ? null : () => _add(context, ref),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Tambah'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, {int qty = 1}) async {
    final uid = ref.read(currentUserProvider).uid;
    final message = ref.read(customerCartViewModelProvider(uid).notifier).add(product, qty);
    showMessage(context, message ?? '$qty ${product.unit} ${product.name} masuk keranjang', isError: message != null);
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/barcode_scanner_sheet.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/category_model.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../subscription/paywall_screen.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  final bool initialCriticalOnly;

  const InventoryScreen({super.key, this.initialCriticalOnly = false});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  int? _selectedCategoryId;
  late bool _criticalOnly;

  @override
  void initState() {
    super.initState();
    _criticalOnly = widget.initialCriticalOnly;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanBarcodeForLookupOrEntry() async {
    final s = ref.read(stringsProvider);
    final code = await showBarcodeScannerSheet(
      context,
      title: s.trEn(
        'Barkod ile Ürün Bul / Hızlı Mal Kabul',
        'Find Product / Quick Stock Entry by Barcode',
      ),
      allowNewRandomBarcode: true,
    );
    if (code == null || !mounted) return;

    final product =
        await ref.read(erpRepositoryProvider).getProductByBarcode(code);
    if (!mounted) return;

    if (product != null) {
      await _showProductDetailSheet(product);
    } else {
      final canAdd = await PaywallGate.ensureProductCapacity(context, ref);
      if (!canAdd || !mounted) return;
      await showProductFormSheet(context, ref, initialBarcode: code);
    }
  }

  Future<void> _handleAddNewProduct() async {
    final canAdd = await PaywallGate.ensureProductCapacity(context, ref);
    if (!canAdd || !mounted) return;
    await showProductFormSheet(context, ref);
  }

  Future<void> _showAddCategoryDialog() async {
    final s = ref.read(stringsProvider);
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _AddCategoryDialog(),
    );
    if (created == true && mounted) {
      AppSnackBar.showSuccess(
        context,
        s.trEn('Kategori eklendi.', 'Category created.'),
      );
    }
  }

  Future<void> _showProductDetailSheet(ProductModel product) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ProductDetailAndMovementsSheet(productId: product.id!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final role = settings.activeRole;
    final lang = settings.language;
    final s = ref.watch(stringsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final productsAsync = ref.watch(allProductsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.trEn('Stok & Ürün Yönetimi', 'Inventory Management')),
        actions: [
          IconButton(
            tooltip: s.trEn(
              'Barkodla Hızlı Mal Kabul',
              'Quick Stock Entry via Barcode',
            ),
            onPressed: _scanBarcodeForLookupOrEntry,
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
          IconButton(
            tooltip: s.trEn('Kategori Ekle', 'Add Category'),
            onPressed: _showAddCategoryDialog,
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_inventory_add',
        onPressed: _handleAddNewProduct,
        icon: const Icon(Icons.add_rounded),
        label: Text(s.trEn('Yeni Ürün', 'New Product')),
      ),
      body: Column(
        children: [
          // Search & Filters Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            color: Theme.of(context).appBarTheme.backgroundColor,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: s.trEn(
                            'Ürün adı veya EAN-13 barkod ara...',
                            'Search product name or EAN-13 barcode...',
                          ),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  icon: const Icon(Icons.clear_rounded),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: s.trEn('Barkod Okut', 'Scan Barcode'),
                      onPressed: _scanBarcodeForLookupOrEntry,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: Text(s.all),
                        selected: !_criticalOnly && _selectedCategoryId == null,
                        onSelected: (_) {
                          setState(() {
                            _criticalOnly = false;
                            _selectedCategoryId = null;
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        avatar: const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: AppColors.rose,
                        ),
                        label: Text(s.trEn('Kritik Stok', 'Critical Stock')),
                        selected: _criticalOnly,
                        onSelected: (v) => setState(() => _criticalOnly = v),
                      ),
                      const SizedBox(width: 8),
                      ...categoriesAsync.maybeWhen(
                        data: (cats) => cats.map(
                          (cat) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(cat.name),
                              selected: _selectedCategoryId == cat.id,
                              onSelected: (v) => setState(
                                () => _selectedCategoryId = v ? cat.id : null,
                              ),
                            ),
                          ),
                        ),
                        orElse: () => const <Widget>[],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Product List + Summary Strip
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Hata: $e')),
              data: (allProducts) {
                final filtered = allProducts.where((p) {
                  if (_criticalOnly && !p.isCritical) return false;
                  if (_selectedCategoryId != null &&
                      p.categoryId != _selectedCategoryId) {
                    return false;
                  }
                  if (_searchQuery.trim().isNotEmpty) {
                    final q = _searchQuery.trim().toLowerCase();
                    if (!p.name.toLowerCase().contains(q) &&
                        !p.barcode.contains(q)) {
                      return false;
                    }
                  }
                  return true;
                }).toList();

                double totalCostVal = 0;
                double totalSaleVal = 0;
                int critCount = 0;
                for (final p in allProducts) {
                  totalCostVal += p.stockCostValue;
                  totalSaleVal += p.stockSaleValue;
                  if (p.isCritical) critCount++;
                }

                return Column(
                  children: [
                    // Role-aware Inventory Summary Banner
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurface
                            : AppColors.lightSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _MiniMetric(
                            label: s.trEn('Çeşit', 'SKUs'),
                            value: '${allProducts.length}',
                          ),
                          _MiniMetric(
                            label: s.trEn('Kritik', 'Critical'),
                            value: '$critCount',
                            valueColor:
                                critCount > 0 ? AppColors.rose : AppColors.emerald,
                          ),
                          if (role.canViewPurchaseCostAndProfit)
                            _MiniMetric(
                              label: s.trEn('Maliyet Değeri', 'Cost Value'),
                              value: AppFormatters.compactCurrency(
                                totalCostVal,
                                lang,
                              ),
                            ),
                          _MiniMetric(
                            label: s.trEn('Satış Değeri', 'Retail Value'),
                            value: AppFormatters.compactCurrency(
                              totalSaleVal,
                              lang,
                            ),
                            valueColor: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? EmptyStateView(
                              icon: Icons.inventory_2_outlined,
                              title: s.trEn(
                                'Ürün Bulunamadı',
                                'No Products Found',
                              ),
                              subtitle: s.trEn(
                                'Arama filtresini değiştirin veya barkod okutarak yeni ürün tanımlayın.',
                                'Adjust your filter or scan a barcode to add a new product.',
                              ),
                              actionLabel: s.trEn('Yeni Ürün Ekle', 'Add Product'),
                              onAction: _handleAddNewProduct,
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (ctx, idx) {
                                final p = filtered[idx];
                                return _ProductCard(
                                  product: p,
                                  canViewCost:
                                      role.canViewPurchaseCostAndProfit,
                                  canDelete: role.canDeleteRecords,
                                  lang: lang,
                                  strings: s,
                                  onTap: () => _showProductDetailSheet(p),
                                  onEdit: () => showProductFormSheet(
                                    context,
                                    ref,
                                    existing: p,
                                  ),
                                  onQuickStock: () =>
                                      _showQuickStockDialog(p),
                                  onDelete: () async {
                                    final ok = await showConfirmDeleteDialog(
                                      context,
                                      strings: s,
                                      title: s.trEn('Ürünü Sil', 'Delete Product'),
                                      message: s.trEn(
                                        '"${p.name}" stok kartını silmek istediğinize emin misiniz?',
                                        'Are you sure you want to delete "${p.name}"?',
                                      ),
                                    );
                                    if (!ok || !context.mounted) return;
                                    await ref
                                        .read(erpRepositoryProvider)
                                        .deleteProduct(p.id!);
                                    if (context.mounted) {
                                      AppSnackBar.showSuccess(
                                        context,
                                        s.trEn(
                                          'Ürün silindi.',
                                          'Product deleted.',
                                        ),
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showQuickStockDialog(ProductModel product) async {
    final s = ref.read(stringsProvider);
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _QuickStockDialog(product: product),
    );
    if (saved == true && mounted) {
      AppSnackBar.showSuccess(
        context,
        s.trEn('Stok hareketi kaydedildi.', 'Stock movement recorded.'),
      );
    }
  }
}

class _AddCategoryDialog extends ConsumerStatefulWidget {
  const _AddCategoryDialog();

  @override
  ConsumerState<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends ConsumerState<_AddCategoryDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(s.trEn('Yeni Kategori Ekle', 'Add New Category')),
      content: SingleChildScrollView(
        child: TextField(
          controller: _ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: s.trEn('Kategori Adı', 'Category Name'),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () async {
            if (_ctrl.text.trim().isEmpty) return;
            await ref
                .read(erpRepositoryProvider)
                .createCategory(_ctrl.text.trim(), '#4F46E5');
            if (context.mounted) Navigator.of(context).pop(true);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _QuickStockDialog extends ConsumerStatefulWidget {
  final ProductModel product;

  const _QuickStockDialog({required this.product});

  @override
  ConsumerState<_QuickStockDialog> createState() => _QuickStockDialogState();
}

class _QuickStockDialogState extends ConsumerState<_QuickStockDialog> {
  String _mode = 'in';
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final s = ref.read(stringsProvider);
    _qtyCtrl = TextEditingController(text: '10');
    _noteCtrl = TextEditingController(
      text: s.trEn('Hızlı Mal Kabul Girişi', 'Quick Stock Receipt'),
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final product = widget.product;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(product.name, style: const TextStyle(fontSize: 16)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${s.trEn("Mevcut Stok", "Current Stock")}: ${AppFormatters.quantity(product.stockQuantity, product.unit)}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'in',
                  label: Text(s.trEn('Mal Kabul (+)', 'Stock In (+)')),
                ),
                ButtonSegment(
                  value: 'count',
                  label: Text(s.trEn('Sayım Eşitle', 'Set Count')),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (sel) {
                setState(() {
                  _mode = sel.first;
                  _qtyCtrl.text = _mode == 'count'
                      ? product.stockQuantity.toStringAsFixed(0)
                      : '10';
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _mode == 'in'
                    ? s.trEn(
                        'Eklenecek Miktar (${product.unit})',
                        'Quantity to Add (${product.unit})',
                      )
                    : s.trEn(
                        'Yeni Net Sayım (${product.unit})',
                        'New Counted Stock (${product.unit})',
                      ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: s.trEn('Açıklama / İrsaliye Notu', 'Note'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () async {
            final val = AppFormatters.parseDouble(_qtyCtrl.text, -1);
            if (val < 0 || (_mode == 'in' && val == 0)) return;
            await ref.read(erpRepositoryProvider).adjustStockTransaction(
                  productId: product.id!,
                  movementType: _mode,
                  quantityOrTarget: val,
                  note: _noteCtrl.text,
                );
            if (context.mounted) Navigator.of(context).pop(true);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _MiniMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.lightSubtext),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  final ProductModel product;
  final bool canViewCost;
  final bool canDelete;
  final AppLanguage lang;
  final AppStrings strings;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onQuickStock;
  final VoidCallback onDelete;

  const _ProductCard({
    required this.product,
    required this.canViewCost,
    required this.canDelete,
    required this.lang,
    required this.strings,
    required this.onTap,
    required this.onEdit,
    required this.onQuickStock,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isCrit = product.isCritical;
    final stockColor = isCrit ? AppColors.rose : AppColors.emerald;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusPill(
                              label: product.barcode,
                              color: AppColors.primary,
                              icon: Icons.qr_code_2_rounded,
                            ),
                            if (product.categoryName != null)
                              StatusPill(
                                label: product.categoryName!,
                                color: AppColors.secondary,
                              ),
                            StatusPill(
                              label: 'KDV %${product.vatRate.toStringAsFixed(0)}',
                              color: AppColors.violet,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppFormatters.currency(product.salePrice, lang),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      if (canViewCost)
                        Text(
                          '${strings.trEn("Alış", "Cost")}: ${AppFormatters.currency(product.purchasePrice, lang)} '
                          '(${AppFormatters.percent(product.profitMarginPercent)})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.emerald,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  StatusPill(
                    label: isCrit
                        ? '${strings.trEn("Kritik Stok", "Low Stock")}: ${AppFormatters.quantity(product.stockQuantity, product.unit)}'
                        : '${strings.trEn("Stok", "Stock")}: ${AppFormatters.quantity(product.stockQuantity, product.unit)}',
                    color: stockColor,
                    icon: isCrit
                        ? Icons.warning_amber_rounded
                        : Icons.inventory_2_outlined,
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: strings.trEn('Hızlı Stok Giriş / Sayım', 'Quick Stock'),
                    onPressed: onQuickStock,
                    icon: const Icon(
                      Icons.add_box_outlined,
                      size: 20,
                      color: AppColors.emerald,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: strings.edit,
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                  if (canDelete)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: strings.delete,
                      onPressed: onDelete,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: AppColors.rose,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductDetailAndMovementsSheet extends ConsumerWidget {
  final int productId;

  const _ProductDetailAndMovementsSheet({required this.productId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dbRevisionProvider);
    final s = ref.watch(stringsProvider);
    final settings = ref.watch(appSettingsProvider);
    final lang = settings.language;
    final canViewCost = settings.activeRole.canViewPurchaseCostAndProfit;
    final repo = ref.watch(erpRepositoryProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      minChildSize: 0.5,
      builder: (ctx, scrollCtrl) => FutureBuilder(
        future: Future.wait([
          repo.getProductById(productId),
          repo.getStockMovements(productId: productId),
        ]),
        builder: (ctx, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final product = snap.data![0] as ProductModel?;
          final movements = snap.data![1] as List<StockMovementModel>;
          if (product == null) return const SizedBox.shrink();

          return ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusPill(
                    label: 'EAN-13: ${product.barcode}',
                    color: AppColors.primary,
                  ),
                  StatusPill(
                    label:
                        '${s.trEn("Mevcut", "In Stock")}: ${AppFormatters.quantity(product.stockQuantity, product.unit)}',
                    color: product.isCritical
                        ? AppColors.rose
                        : AppColors.emerald,
                  ),
                  StatusPill(
                    label:
                        '${s.trEn("Kritik Eşik", "Threshold")}: ${AppFormatters.quantity(product.criticalStock, product.unit)}',
                    color: AppColors.amber,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _MiniMetric(
                        label: s.trEn('Satış Fiyatı (+KDV Hariç)', 'Sale Price'),
                        value: AppFormatters.currency(product.salePrice, lang),
                        valueColor: AppColors.primary,
                      ),
                      _MiniMetric(
                        label: s.trEn('KDV Dahil Satış', 'Incl. VAT'),
                        value: AppFormatters.currency(
                          product.salePriceWithVat,
                          lang,
                        ),
                      ),
                      if (canViewCost)
                        _MiniMetric(
                          label: s.trEn('Birim Kâr', 'Unit Profit'),
                          value: AppFormatters.currency(
                            product.unitProfit,
                            lang,
                          ),
                          valueColor: AppColors.emerald,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                s.trEn(
                  'Stok Hareket Geçmişi (${movements.length})',
                  'Stock Movement History (${movements.length})',
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (movements.isEmpty)
                Text(
                  s.trEn(
                    'Henüz stok hareketi bulunmuyor.',
                    'No stock movements yet.',
                  ),
                )
              else
                for (final mv in movements)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 17,
                        backgroundColor: (mv.quantityChange >= 0
                                ? AppColors.emerald
                                : AppColors.rose)
                            .withValues(alpha: 0.14),
                        child: Icon(
                          mv.quantityChange >= 0
                              ? Icons.south_west_rounded
                              : Icons.north_east_rounded,
                          size: 17,
                          color: mv.quantityChange >= 0
                              ? AppColors.emerald
                              : AppColors.rose,
                        ),
                      ),
                      title: Text(
                        '${s.stockMovementLabel(mv.type)} • ${mv.quantityChange >= 0 ? "+" : ""}${AppFormatters.quantity(mv.quantityChange, product.unit)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        '${mv.note}\n${AppFormatters.dateTime(mv.createdAt, lang)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      isThreeLine: true,
                      trailing: Text(
                        '${AppFormatters.quantity(mv.previousStock)} → ${AppFormatters.quantity(mv.newStock)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> showProductFormSheet(
  BuildContext context,
  WidgetRef ref, {
  ProductModel? existing,
  String? initialBarcode,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ProductFormSheet(
      existing: existing,
      initialBarcode: initialBarcode,
    ),
  );
}

class _ProductFormSheet extends ConsumerStatefulWidget {
  final ProductModel? existing;
  final String? initialBarcode;

  const _ProductFormSheet({this.existing, this.initialBarcode});

  @override
  ConsumerState<_ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<_ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _purchaseCtrl;
  late final TextEditingController _saleCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _criticalCtrl;

  int? _categoryId;
  String _unit = 'Adet';
  double _vatRate = 20.0;
  bool _saving = false;

  static const _units = ['Adet', 'Kg', 'Koli', 'Litre'];
  static const _vatOptions = [0.0, 1.0, 10.0, 20.0];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _barcodeCtrl = TextEditingController(
      text: e?.barcode ??
          widget.initialBarcode ??
          AppFormatters.generateValidEan13(),
    );
    _purchaseCtrl = TextEditingController(
      text: e != null ? e.purchasePrice.toStringAsFixed(2) : '100',
    );
    _saleCtrl = TextEditingController(
      text: e != null ? e.salePrice.toStringAsFixed(2) : '150',
    );
    _stockCtrl = TextEditingController(
      text: e != null ? e.stockQuantity.toStringAsFixed(0) : '10',
    );
    _criticalCtrl = TextEditingController(
      text: e != null ? e.criticalStock.toStringAsFixed(0) : '5',
    );
    _categoryId = e?.categoryId;
    _unit = e?.unit ?? 'Adet';
    _vatRate = e?.vatRate ?? 20.0;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _barcodeCtrl.dispose();
    _purchaseCtrl.dispose();
    _saleCtrl.dispose();
    _stockCtrl.dispose();
    _criticalCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final s = ref.read(stringsProvider);
    final canViewCost =
        ref.read(appSettingsProvider).activeRole.canViewPurchaseCostAndProfit;

    final purchasePrice = canViewCost
        ? AppFormatters.parseDouble(_purchaseCtrl.text)
        : (widget.existing?.purchasePrice ?? 0.0);

    final model = ProductModel(
      id: widget.existing?.id,
      categoryId: _categoryId,
      name: _nameCtrl.text.trim(),
      barcode: _barcodeCtrl.text.trim(),
      unit: _unit,
      purchasePrice: purchasePrice,
      salePrice: AppFormatters.parseDouble(_saleCtrl.text),
      vatRate: _vatRate,
      stockQuantity: AppFormatters.parseDouble(_stockCtrl.text),
      criticalStock: AppFormatters.parseDouble(_criticalCtrl.text, 5),
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
    );

    try {
      await ref.read(erpRepositoryProvider).saveProduct(model);
      if (!mounted) return;
      Navigator.of(context).pop();
      AppSnackBar.showSuccess(
        context,
        s.trEn('Ürün başarıyla kaydedildi.', 'Product saved successfully.'),
      );
    } on StateError catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (err.message == 'BARCODE_EXISTS') {
        AppSnackBar.showError(
          context,
          s.trEn(
            'Bu barkod başka bir üründe kayıtlı!',
            'This barcode is already registered to another product!',
          ),
        );
      } else {
        AppSnackBar.showError(context, err.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final canViewCost =
        ref.watch(appSettingsProvider).activeRole.canViewPurchaseCostAndProfit;
    final cats = ref.watch(categoriesProvider).asData?.value ?? <CategoryModel>[];
    if (_categoryId == null && cats.isNotEmpty) {
      _categoryId = cats.first.id;
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? s.trEn('Yeni Ürün Tanımla', 'Create New Product')
                          : s.trEn('Ürün Kartını Düzenle', 'Edit Product'),
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: s.trEn('Ürün Adı *', 'Product Name *'),
                  prefixIcon: const Icon(Icons.inventory_2_outlined),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? s.trEn('Ürün adı zorunludur', 'Product name is required')
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _barcodeCtrl,
                      decoration: InputDecoration(
                        labelText: s.trEn('EAN-13 Barkod *', 'EAN-13 Barcode *'),
                        prefixIcon: const Icon(Icons.qr_code_2_rounded),
                      ),
                      validator: (v) => (v == null || v.trim().length < 4)
                          ? s.trEn('Geçerli barkod girin', 'Valid barcode required')
                          : null,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: s.trEn('Kameradan Okut', 'Scan Camera'),
                    onPressed: () async {
                      final scanned = await showBarcodeScannerSheet(
                        context,
                        allowNewRandomBarcode: true,
                      );
                      if (scanned != null) {
                        setState(() => _barcodeCtrl.text = scanned);
                      }
                    },
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                  ),
                  IconButton.filledTonal(
                    tooltip: s.trEn('EAN-13 Üret', 'Generate EAN-13'),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(
                        () => _barcodeCtrl.text =
                            AppFormatters.generateValidEan13(),
                      );
                    },
                    icon: const Icon(Icons.auto_awesome_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _categoryId,
                      decoration: InputDecoration(
                        labelText: s.trEn('Kategori', 'Category'),
                      ),
                      items: cats
                          .map(
                            (c) => DropdownMenuItem<int?>(
                              value: c.id,
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _categoryId = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _unit,
                      decoration: InputDecoration(
                        labelText: s.trEn('Birim', 'Unit'),
                      ),
                      items: _units
                          .map(
                            (u) => DropdownMenuItem(value: u, child: Text(u)),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _unit = v ?? 'Adet'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (canViewCost) ...[
                    Expanded(
                      child: TextFormField(
                        controller: _purchaseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.trEn('Alış Fiyatı (₺)', 'Cost Price (₺)'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: TextFormField(
                      controller: _saleCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: s.trEn('Satış Fiyatı (₺) *', 'Sale Price (₺) *'),
                      ),
                      validator: (v) => AppFormatters.parseDouble(v ?? '', -1) < 0
                          ? s.trEn('Geçersiz fiyat', 'Invalid price')
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<double>(
                      initialValue: _vatOptions.contains(_vatRate)
                          ? _vatRate
                          : 20.0,
                      decoration: const InputDecoration(labelText: 'KDV (%)'),
                      items: _vatOptions
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text('%${r.toStringAsFixed(0)}'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _vatRate = v ?? 20.0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stockCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: s.trEn('Mevcut Stok', 'Current Stock'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _criticalCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: s.trEn(
                          'Kritik Stok Eşiği',
                          'Critical Threshold',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.check_rounded),
                label: Text(s.save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

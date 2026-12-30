import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/barcode_scanner_sheet.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/account_model.dart';
import '../../data/models/contact_model.dart';
import '../../data/models/invoice_model.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../../data/services/pdf_report_service.dart';
import '../inventory/inventory_screen.dart';
import '../subscription/paywall_screen.dart';

class PosScreen extends ConsumerStatefulWidget {
  final bool initialPurchaseMode;

  const PosScreen({super.key, this.initialPurchaseMode = false});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  late bool _isPurchaseMode;
  final List<CartDraftLine> _cart = [];
  final TextEditingController _barcodeInputCtrl = TextEditingController();
  int? _selectedContactId;

  @override
  void initState() {
    super.initState();
    final canPurchase =
        ref.read(appSettingsProvider).activeRole.canCreatePurchaseInvoice;
    _isPurchaseMode = canPurchase && widget.initialPurchaseMode;
  }

  @override
  void dispose() {
    _barcodeInputCtrl.dispose();
    super.dispose();
  }

  double get _rawSubtotal =>
      _cart.fold(0.0, (sum, line) => sum + line.grossTotal);

  double get _lineDiscountsSum =>
      _cart.fold(0.0, (sum, line) => sum + line.lineDiscount);

  double get _netBeforeGlobal =>
      _cart.fold(0.0, (sum, line) => sum + line.netExclVat);

  double get _totalVat =>
      _cart.fold(0.0, (sum, line) => sum + line.vatAmount);

  double get _grandTotal => _netBeforeGlobal + _totalVat;

  void _addProductToCart(ProductModel product) {
    HapticFeedback.lightImpact();
    final s = ref.read(stringsProvider);

    final idx = _cart.indexWhere((c) => c.product.id == product.id);
    final currentQtyInCart = idx >= 0 ? _cart[idx].quantity : 0.0;

    if (!_isPurchaseMode && currentQtyInCart + 1 > product.stockQuantity) {
      AppSnackBar.showError(
        context,
        s.trEn(
          'Yetersiz stok: "${product.name}" (Mevcut: ${AppFormatters.quantity(product.stockQuantity, product.unit)})',
          'Insufficient stock for "${product.name}" (Available: ${AppFormatters.quantity(product.stockQuantity, product.unit)})',
        ),
      );
      return;
    }

    setState(() {
      if (idx >= 0) {
        _cart[idx] = _cart[idx].copyWith(quantity: _cart[idx].quantity + 1);
      } else {
        _cart.add(
          CartDraftLine(
            product: product,
            quantity: 1,
            unitPrice:
                _isPurchaseMode ? product.purchasePrice : product.salePrice,
          ),
        );
      }
    });
  }

  Future<void> _handleBarcodeCode(String code) async {
    final clean = code.trim();
    if (clean.isEmpty) return;
    final s = ref.read(stringsProvider);
    final product =
        await ref.read(erpRepositoryProvider).getProductByBarcode(clean);
    if (!mounted) return;
    if (product != null) {
      _barcodeInputCtrl.clear();
      _addProductToCart(product);
    } else {
      AppSnackBar.showError(
        context,
        s.trEn(
          'Barkod ($clean) bulunamadı. Yeni ürün olarak ekleyebilirsiniz.',
          'Barcode ($clean) not found. You can add it as a new product.',
        ),
      );
      final canAdd = await PaywallGate.ensureProductCapacity(context, ref);
      if (!canAdd || !mounted) return;
      await showProductFormSheet(context, ref, initialBarcode: clean);
    }
  }

  Future<void> _openScanner() async {
    final s = ref.read(stringsProvider);
    final code = await showBarcodeScannerSheet(
      context,
      title: _isPurchaseMode
          ? s.trEn('Alım İçin Barkod Okut', 'Scan Barcode for Purchase')
          : s.trEn('Satış İçin Barkod Okut (POS)', 'Scan Barcode for POS Sale'),
    );
    if (code != null && mounted) {
      await _handleBarcodeCode(code);
    }
  }

  Future<void> _editCartLineDialog(int index) async {
    final line = _cart[index];
    final result = await showDialog<({bool remove, CartDraftLine? updated})>(
      context: context,
      builder: (_) => _EditCartLineDialog(
        line: line,
        isPurchaseMode: _isPurchaseMode,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result.remove) {
        _cart.removeAt(index);
      } else if (result.updated != null) {
        _cart[index] = result.updated!;
      }
    });
  }

  Future<void> _openCheckoutSheet(
    List<ContactModel> contacts,
    List<AccountModel> accounts,
  ) async {
    if (_cart.isEmpty) return;
    final created = await showModalBottomSheet<InvoiceModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PosCheckoutBottomSheet(
        isPurchaseMode: _isPurchaseMode,
        cart: List<CartDraftLine>.from(_cart),
        rawSubtotal: _rawSubtotal,
        lineDiscountsSum: _lineDiscountsSum,
        netBeforeGlobal: _netBeforeGlobal,
        contacts: contacts,
        accounts: accounts,
        initialContactId: _selectedContactId,
        onContactCreated: (newId) => _selectedContactId = newId,
      ),
    );

    if (created != null && mounted) {
      setState(() => _cart.clear());
      await _showSuccessReceiptDialog(created);
    }
  }

  Future<void> _showSuccessReceiptDialog(InvoiceModel invoice) async {
    HapticFeedback.mediumImpact();
    final s = ref.read(stringsProvider);
    final settings = ref.read(appSettingsProvider);
    final lang = settings.language;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.emerald,
              size: 28,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s.trEn('İşlem Tamamlandı!', 'Transaction Complete!'),
                style: const TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${s.trEn("Belge No", "Invoice No")}: ${invoice.invoiceNo}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text('${s.trEn("Cari", "Party")}: ${invoice.contactName ?? "-"}'),
              const SizedBox(height: 4),
              Text(
                '${s.trEn("Ödeme", "Payment")}: ${s.paymentMethodLabel(invoice.paymentMethod)}',
              ),
              const SizedBox(height: 8),
              Text(
                AppFormatters.currency(invoice.grandTotal, lang),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.close),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final ok = await PaywallGate.ensureProFeature(
                context,
                ref,
                featureNameTr: 'PDF Fatura Oluşturma',
                featureNameEn: 'PDF Invoice Generation',
              );
              if (!ok || !mounted) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PdfDocumentPreviewScreen(
                    title: invoice.invoiceNo,
                    pdfFileName: '${invoice.invoiceNo}.pdf',
                    buildBytes: () => PdfReportService.buildInvoicePdf(
                      invoice: invoice,
                      lang: lang,
                      company: ref.read(appSettingsProvider).companyProfile,
                    ),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
            label: Text(s.trEn('PDF Fatura', 'PDF Invoice')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final role = settings.activeRole;
    final lang = settings.language;
    final s = ref.watch(stringsProvider);
    final productsAsync = ref.watch(allProductsProvider);
    final contactsAsync = ref.watch(allContactsProvider);
    final accountsAsync = ref.watch(allAccountsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!role.canCreatePurchaseInvoice && _isPurchaseMode) {
      _isPurchaseMode = false;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isPurchaseMode
              ? s.trEn('Barkodlu Ürün Alımı', 'Barcode Stock Purchase')
              : s.trEn('Barkodlu Hızlı Satış (POS)', 'Fast Barcode POS'),
        ),
        actions: [
          if (_cart.isNotEmpty)
            TextButton.icon(
              onPressed: () => setState(() => _cart.clear()),
              icon: const Icon(
                Icons.remove_shopping_cart_outlined,
                size: 18,
                color: AppColors.rose,
              ),
              label: Text(
                s.trEn('Temizle', 'Clear'),
                style: const TextStyle(color: AppColors.rose),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            color: Theme.of(context).appBarTheme.backgroundColor,
            child: Column(
              children: [
                if (role.canCreatePurchaseInvoice) ...[
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        icon: const Icon(Icons.point_of_sale_rounded, size: 17),
                        label: Text(s.trEn('Hızlı Satış (POS)', 'POS Sale')),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: const Icon(
                          Icons.local_shipping_outlined,
                          size: 17,
                        ),
                        label: Text(
                          s.trEn('Tedarikçiden Alım', 'Supplier Purchase'),
                        ),
                      ),
                    ],
                    selected: {_isPurchaseMode},
                    onSelectionChanged: (sel) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _isPurchaseMode = sel.first;
                        _cart.clear();
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _barcodeInputCtrl,
                        keyboardType: TextInputType.number,
                        onSubmitted: _handleBarcodeCode,
                        decoration: InputDecoration(
                          hintText: s.trEn(
                            'Barkod okutun veya yazıp Enter\'a basın...',
                            'Scan or type barcode & press Enter...',
                          ),
                          prefixIcon: const Icon(Icons.qr_code_2_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _openScanner,
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                      label: Text(s.trEn('Kamera / Simüle', 'Scan / Sim')),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                productsAsync.maybeWhen(
                  data: (products) => SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: products.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (ctx, idx) {
                        final p = products[idx];
                        final price =
                            _isPurchaseMode ? p.purchasePrice : p.salePrice;
                        return ActionChip(
                          avatar: Icon(
                            Icons.add_circle_outline_rounded,
                            size: 16,
                            color: p.isCritical && !_isPurchaseMode
                                ? AppColors.rose
                                : AppColors.primary,
                          ),
                          label: Text(
                            '${p.name} • ${AppFormatters.currency(price, lang)}',
                            style: const TextStyle(fontSize: 11.8),
                          ),
                          onPressed: () => _addProductToCart(p),
                        );
                      },
                    ),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          Expanded(
            child: _cart.isEmpty
                ? EmptyStateView(
                    icon: Icons.qr_code_scanner_rounded,
                    title: s.trEn('Sepetiniz Boş', 'Cart is Empty'),
                    subtitle: s.trEn(
                      'Kamera ile barkod okutun, simülatörden örnek barkod seçin veya üstteki hızlı ürün butonlarına dokunun.',
                      'Scan a barcode with camera, simulate a sample barcode, or tap any quick product chip above.',
                    ),
                    actionLabel: s.trEn(
                      'Barkod Okuyucuyu Aç',
                      'Open Barcode Scanner',
                    ),
                    onAction: _openScanner,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _cart.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) {
                      final line = _cart[idx];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => _editCartLineDialog(idx),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        line.product.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${AppFormatters.currency(line.unitPrice, lang)} / ${line.product.unit} • KDV %${line.product.vatRate.toStringAsFixed(0)}'
                                        '${line.lineDiscount > 0 ? " • İsk: -${AppFormatters.currency(line.lineDiscount, lang)}" : ""}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: isDark
                                              ? AppColors.darkSubtext
                                              : AppColors.lightSubtext,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton.outlined(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        if (line.quantity <= 1) {
                                          _cart.removeAt(idx);
                                        } else {
                                          _cart[idx] = line.copyWith(
                                            quantity: line.quantity - 1,
                                          );
                                        }
                                      });
                                    },
                                    icon: const Icon(
                                      Icons.remove_rounded,
                                      size: 16,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      AppFormatters.quantity(line.quantity),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  IconButton.outlined(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        _addProductToCart(line.product),
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 16,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    AppFormatters.currency(
                                      line.lineTotalInclVat,
                                      lang,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _editCartLineDialog(idx),
                                    child: Text(
                                      s.trEn('İskonto/Fiyat', 'Edit Line'),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.secondary,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_cart.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                border: Border(
                  top: BorderSide(
                    color:
                        isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_cart.length} ${s.trEn("Kalem", "Items")} • KDV: ${AppFormatters.currency(_totalVat, lang)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark
                                  ? AppColors.darkSubtext
                                  : AppColors.lightSubtext,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppFormatters.currency(_grandTotal, lang),
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _isPurchaseMode
                            ? AppColors.secondary
                            : AppColors.emeraldDark,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                      ),
                      onPressed: () {
                        final contacts =
                            contactsAsync.asData?.value ?? <ContactModel>[];
                        final accounts =
                            accountsAsync.asData?.value ?? <AccountModel>[];
                        _openCheckoutSheet(contacts, accounts);
                      },
                      icon: const Icon(Icons.payments_rounded),
                      label: Text(
                        _isPurchaseMode
                            ? s.trEn('Alımı Tamamla', 'Checkout Purchase')
                            : s.trEn('Tahsilata Geç', 'Proceed to Pay'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditCartLineDialog extends ConsumerStatefulWidget {
  final CartDraftLine line;
  final bool isPurchaseMode;

  const _EditCartLineDialog({
    required this.line,
    required this.isPurchaseMode,
  });

  @override
  ConsumerState<_EditCartLineDialog> createState() =>
      _EditCartLineDialogState();
}

class _EditCartLineDialogState extends ConsumerState<_EditCartLineDialog> {
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _discCtrl;

  @override
  void initState() {
    super.initState();
    final l = widget.line;
    _qtyCtrl = TextEditingController(
      text: l.quantity.toStringAsFixed(
        l.quantity == l.quantity.roundToDouble() ? 0 : 2,
      ),
    );
    _priceCtrl = TextEditingController(text: l.unitPrice.toStringAsFixed(2));
    _discCtrl = TextEditingController(text: l.lineDiscount.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _discCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final line = widget.line;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(line.product.name, style: const TextStyle(fontSize: 16)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.trEn(
                  'Miktar (${line.product.unit})',
                  'Quantity (${line.product.unit})',
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.trEn('Birim Fiyat (₺)', 'Unit Price (₺)'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _discCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.trEn('Kalem İskontosu (₺)', 'Line Discount (₺)'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () {
            final q = AppFormatters.parseDouble(_qtyCtrl.text, 1);
            final p =
                AppFormatters.parseDouble(_priceCtrl.text, line.unitPrice);
            final d = AppFormatters.parseDouble(_discCtrl.text, 0);
            if (q <= 0) {
              Navigator.of(context).pop((remove: true, updated: null));
              return;
            }
            if (!widget.isPurchaseMode && q > line.product.stockQuantity) {
              AppSnackBar.showError(
                context,
                s.trEn('Stok miktarı aşıldı!', 'Exceeds available stock!'),
              );
              return;
            }
            Navigator.of(context).pop((
              remove: false,
              updated: line.copyWith(
                quantity: q,
                unitPrice: p,
                lineDiscount: d,
              ),
            ));
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _PosCheckoutBottomSheet extends ConsumerStatefulWidget {
  final bool isPurchaseMode;
  final List<CartDraftLine> cart;
  final double rawSubtotal;
  final double lineDiscountsSum;
  final double netBeforeGlobal;
  final List<ContactModel> contacts;
  final List<AccountModel> accounts;
  final int? initialContactId;
  final ValueChanged<int> onContactCreated;

  const _PosCheckoutBottomSheet({
    required this.isPurchaseMode,
    required this.cart,
    required this.rawSubtotal,
    required this.lineDiscountsSum,
    required this.netBeforeGlobal,
    required this.contacts,
    required this.accounts,
    this.initialContactId,
    required this.onContactCreated,
  });

  @override
  ConsumerState<_PosCheckoutBottomSheet> createState() =>
      _PosCheckoutBottomSheetState();
}

class _PosCheckoutBottomSheetState
    extends ConsumerState<_PosCheckoutBottomSheet> {
  late List<ContactModel> _eligibleContacts;
  late List<AccountModel> _cashAccounts;
  late List<AccountModel> _bankAccounts;
  late int _chosenContactId;
  int? _cashAccId;
  int? _bankAccId;
  String _method = 'cash';
  DateTime _dueDate = DateTime.now().add(const Duration(days: 15));
  bool _submitting = false;

  late final TextEditingController _globalDiscCtrl;
  late final TextEditingController _splitCashCtrl;
  late final TextEditingController _splitBankCtrl;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _cashAccounts = widget.accounts.where((a) => a.isCash).toList();
    _bankAccounts = widget.accounts.where((a) => a.isBank).toList();
    _eligibleContacts = widget.isPurchaseMode
        ? widget.contacts.where((c) => !c.isWalkIn).toList()
        : List<ContactModel>.from(widget.contacts);
    if (_eligibleContacts.isEmpty && widget.contacts.isNotEmpty) {
      _eligibleContacts = List<ContactModel>.from(widget.contacts);
    }

    _chosenContactId = widget.initialContactId != null &&
            _eligibleContacts.any((c) => c.id == widget.initialContactId)
        ? widget.initialContactId!
        : (_eligibleContacts.isNotEmpty ? _eligibleContacts.first.id! : 1);

    _cashAccId = _cashAccounts.isNotEmpty ? _cashAccounts.first.id : null;
    _bankAccId = _bankAccounts.isNotEmpty ? _bankAccounts.first.id : null;

    final initGrand = _computeFinalGrand(0);
    _globalDiscCtrl = TextEditingController();
    _splitCashCtrl = TextEditingController(
      text: (initGrand * 0.5).toStringAsFixed(2),
    );
    _splitBankCtrl = TextEditingController(
      text: (initGrand * 0.5).toStringAsFixed(2),
    );
    _noteCtrl = TextEditingController();
  }

  double _computePreviewVat(double discVal) {
    final rawNet = widget.netBeforeGlobal;
    if (rawNet <= 0) return 0.0;
    double vat = 0.0;
    for (final l in widget.cart) {
      final share = discVal * (l.netExclVat / rawNet);
      final net = (l.netExclVat - share).clamp(0.0, double.infinity);
      vat += net * (l.product.vatRate / 100.0);
    }
    return vat;
  }

  double _computeFinalGrand(double discVal) {
    return (widget.netBeforeGlobal - discVal) + _computePreviewVat(discVal);
  }

  @override
  void dispose() {
    _globalDiscCtrl.dispose();
    _splitCashCtrl.dispose();
    _splitBankCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;

    if (_eligibleContacts.isEmpty) {
      return const SizedBox.shrink();
    }

    final discVal = AppFormatters.parseDouble(_globalDiscCtrl.text, 0)
        .clamp(0.0, widget.netBeforeGlobal);
    final previewVat = _computePreviewVat(discVal);
    final finalGrand = (widget.netBeforeGlobal - discVal) + previewVat;
    final selectedContact = _eligibleContacts.firstWhere(
      (c) => c.id == _chosenContactId,
      orElse: () => _eligibleContacts.first,
    );

    final splitCash = AppFormatters.parseDouble(_splitCashCtrl.text, 0);
    final splitBank = AppFormatters.parseDouble(_splitBankCtrl.text, 0);
    final splitRemainingCredit =
        (finalGrand - splitCash - splitBank).clamp(0.0, double.infinity);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  widget.isPurchaseMode
                      ? Icons.local_shipping_outlined
                      : Icons.point_of_sale_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.isPurchaseMode
                        ? s.trEn(
                            'Alım Faturasını Tamamla',
                            'Complete Purchase Invoice',
                          )
                        : s.trEn(
                            'Satış & Ödeme Tamamla',
                            'Complete POS Checkout',
                          ),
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
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('contact_dd_${_eligibleContacts.length}'),
                    initialValue: _chosenContactId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: widget.isPurchaseMode
                          ? s.trEn('Tedarikçi / Cari', 'Supplier')
                          : s.trEn('Müşteri / Cari', 'Customer'),
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                    items: _eligibleContacts
                        .map(
                          (c) => DropdownMenuItem<int>(
                            value: c.id!,
                            child: Text(
                              c.isWalkIn
                                  ? c.name
                                  : '${c.name} (${AppFormatters.currency(c.balance, lang)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _chosenContactId = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: s.trEn('Hızlı Cari Ekle', 'Quick Add Contact'),
                  onPressed: () async {
                    final canAdd = await PaywallGate.ensureContactCapacity(
                      context,
                      ref,
                    );
                    if (!canAdd || !context.mounted) return;
                    final createdContact =
                        await showDialog<ContactModel>(
                      context: context,
                      builder: (_) => _QuickCreateContactDialog(
                        isSupplier: widget.isPurchaseMode,
                      ),
                    );
                    if (createdContact != null && mounted) {
                      setState(() {
                        _eligibleContacts = [
                          ..._eligibleContacts,
                          createdContact,
                        ];
                        _chosenContactId = createdContact.id!;
                      });
                      widget.onContactCreated(createdContact.id!);
                    }
                  },
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _globalDiscCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: s.trEn(
                  'Genel Fatura İskontosu (₺)',
                  'Global Invoice Discount (₺)',
                ),
                prefixIcon: const Icon(Icons.discount_outlined),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              s.trEn('Ödeme Yöntemi', 'Payment Method'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.payments_outlined, size: 17),
                  label: Text(s.trEn('Nakit (Kasa)', 'Cash')),
                  selected: _method == 'cash',
                  onSelected: (_) => setState(() => _method = 'cash'),
                ),
                ChoiceChip(
                  avatar: const Icon(Icons.credit_card_rounded, size: 17),
                  label: Text(s.trEn('Kart / Banka', 'Card / Bank')),
                  selected: _method == 'bank',
                  onSelected: (_) => setState(() => _method = 'bank'),
                ),
                ChoiceChip(
                  avatar: const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 17,
                  ),
                  label: Text(s.trEn('Veresiye (Cari)', 'On Credit')),
                  selected: _method == 'credit',
                  onSelected: (_) => setState(() => _method = 'credit'),
                ),
                ChoiceChip(
                  avatar: const Icon(Icons.call_split_rounded, size: 17),
                  label: Text(s.trEn('Parçalı Ödeme', 'Split')),
                  selected: _method == 'split',
                  onSelected: (_) {
                    _splitCashCtrl.text = (finalGrand * 0.5).toStringAsFixed(2);
                    _splitBankCtrl.text = (finalGrand * 0.5).toStringAsFixed(2);
                    setState(() => _method = 'split');
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            if ((_method == 'cash' || _method == 'split') &&
                _cashAccounts.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                initialValue: _cashAccId,
                decoration: InputDecoration(
                  labelText: s.trEn('Kasa Hesabı', 'Cash Register'),
                ),
                items: _cashAccounts
                    .map(
                      (a) => DropdownMenuItem<int>(
                        value: a.id!,
                        child: Text(a.name),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _cashAccId = v),
              ),
              const SizedBox(height: 10),
            ],
            if ((_method == 'bank' || _method == 'split') &&
                _bankAccounts.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                initialValue: _bankAccId,
                decoration: InputDecoration(
                  labelText: s.trEn('Banka / POS Hesabı', 'Bank / POS'),
                ),
                items: _bankAccounts
                    .map(
                      (a) => DropdownMenuItem<int>(
                        value: a.id!,
                        child: Text('${a.name} (${a.bankName})'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _bankAccId = v),
              ),
              const SizedBox(height: 10),
            ],
            if (_method == 'split') ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _splitCashCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: s.trEn('Nakit Tutarı', 'Cash Amount'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _splitBankCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: s.trEn('Banka/Kart Tutarı', 'Card Amount'),
                      ),
                    ),
                  ),
                ],
              ),
              if (splitRemainingCredit > 0.01)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    s.trEn(
                      'Kalan ${AppFormatters.currency(splitRemainingCredit, lang)} cari hesaba veresiye işlenecek.',
                      'Remaining ${AppFormatters.currency(splitRemainingCredit, lang)} will be booked on credit.',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.amber,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
            ],
            if (_method == 'credit' ||
                (_method == 'split' && splitRemainingCredit > 0.01)) ...[
              if (selectedContact.isWalkIn)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppColors.rose.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    s.trEn(
                      'Veresiye işlem için lütfen Perakende Müşteri yerine kayıtlı bir müşteri seçin veya + butonuyla ekleyin.',
                      'Please select a named customer instead of Walk-in Customer for credit sales.',
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.rose,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dueDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null && mounted) {
                    setState(() => _dueDate = picked);
                  }
                },
                icon: const Icon(Icons.event_rounded, size: 18),
                label: Text(
                  '${s.trEn("Ödeme Vade Tarihi", "Due Date")}: ${AppFormatters.date(_dueDate, lang)}',
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText:
                    s.trEn('Fatura Notu (Opsiyonel)', 'Note (Optional)'),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _TotalRow(
                    label: s.trEn('Ara Toplam', 'Subtotal'),
                    value: AppFormatters.currency(widget.rawSubtotal, lang),
                  ),
                  if (widget.lineDiscountsSum + discVal > 0)
                    _TotalRow(
                      label: s.trEn('Toplam İskonto', 'Total Discount'),
                      value:
                          '-${AppFormatters.currency(widget.lineDiscountsSum + discVal, lang)}',
                      color: AppColors.rose,
                    ),
                  _TotalRow(
                    label: s.trEn('Toplam KDV', 'Total VAT'),
                    value: AppFormatters.currency(previewVat, lang),
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.trEn('ÖDENECEK TOPLAM', 'GRAND TOTAL'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        AppFormatters.currency(finalGrand, lang),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: widget.isPurchaseMode
                    ? AppColors.secondary
                    : AppColors.emeraldDark,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onPressed: _submitting
                  ? null
                  : () async {
                      setState(() => _submitting = true);
                      try {
                        final roleName =
                            ref.read(appSettingsProvider).activeRole.name;
                        final created = await ref
                            .read(erpRepositoryProvider)
                            .createInvoiceTransaction(
                              type:
                                  widget.isPurchaseMode ? 'purchase' : 'sale',
                              contactId: _chosenContactId,
                              lines: widget.cart,
                              globalDiscount: discVal,
                              paymentMethod: _method,
                              cashAccountId: _cashAccId,
                              bankAccountId: _bankAccId,
                              splitCashAmount: splitCash,
                              splitBankAmount: splitBank,
                              dueDate: _dueDate,
                              notes: _noteCtrl.text,
                              createdByRole: roleName,
                            );
                        if (!context.mounted) return;
                        Navigator.of(context).pop(created);
                      } on StateError catch (err) {
                        if (!mounted) return;
                        setState(() => _submitting = false);
                        final msg = err.message == 'WALK_IN_CANNOT_USE_CREDIT'
                            ? s.trEn(
                                'Perakende müşteriye veresiye satış yapılamaz!',
                                'Walk-in customer cannot be billed on credit!',
                              )
                            : err.message;
                        AppSnackBar.showError(context, msg);
                      }
                    },
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                widget.isPurchaseMode
                    ? s.trEn('Alımı Kaydet & Stoğa İşle', 'Save Purchase')
                    : s.trEn('Satışı Tamamla & Fatura Kes', 'Complete Sale'),
                style: const TextStyle(fontSize: 15.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickCreateContactDialog extends ConsumerStatefulWidget {
  final bool isSupplier;

  const _QuickCreateContactDialog({required this.isSupplier});

  @override
  ConsumerState<_QuickCreateContactDialog> createState() =>
      _QuickCreateContactDialogState();
}

class _QuickCreateContactDialogState
    extends ConsumerState<_QuickCreateContactDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        widget.isSupplier
            ? s.trEn('Hızlı Tedarikçi Ekle', 'Quick Add Supplier')
            : s.trEn('Hızlı Müşteri Ekle', 'Quick Add Customer'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: s.trEn('Ad Soyad / Ünvan *', 'Name / Title *'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: s.trEn('Telefon', 'Phone'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () async {
            if (_nameCtrl.text.trim().isEmpty) return;
            final draft = ContactModel(
              type: widget.isSupplier ? 'supplier' : 'customer',
              name: _nameCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
              createdAt: DateTime.now(),
            );
            final id = await ref.read(erpRepositoryProvider).saveContact(draft);
            if (!context.mounted) return;
            Navigator.of(context).pop(draft.copyWith(id: id));
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _TotalRow({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/account_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../subscription/paywall_screen.dart';

class CashBankScreen extends ConsumerStatefulWidget {
  const CashBankScreen({super.key});

  @override
  ConsumerState<CashBankScreen> createState() => _CashBankScreenState();
}

class _CashBankScreenState extends ConsumerState<CashBankScreen> {
  int? _selectedAccountId;
  DateTimeRange? _dateRange;

  Future<void> _showAddAccountDialog(int currentCount) async {
    final tier = ref.read(appSettingsProvider).subscriptionTier;
    if (tier.maxAccounts != null && currentCount >= tier.maxAccounts!) {
      final ok = await PaywallGate.ensureBusinessFeature(
        context,
        ref,
        featureNameTr: 'Sınırsız Kasa & Banka Hesabı',
        featureNameEn: 'Unlimited Cash & Bank Accounts',
      );
      if (!ok || !mounted) return;
    }

    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _AddAccountDialog(),
    );

    if (created == true && mounted) {
      final s = ref.read(stringsProvider);
      AppSnackBar.showSuccess(
        context,
        s.trEn('Hesap oluşturuldu.', 'Account created.'),
      );
    }
  }

  Future<void> _showIncomeExpenseDialog(
    List<AccountModel> accounts, {
    required bool isIncome,
  }) async {
    if (accounts.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _IncomeExpenseDialog(
        accounts: accounts,
        initialAccountId: _selectedAccountId,
        isIncome: isIncome,
      ),
    );
    if (ok == true && mounted) {
      final s = ref.read(stringsProvider);
      AppSnackBar.showSuccess(
        context,
        s.trEn('İşlem kaydedildi.', 'Transaction recorded.'),
      );
    }
  }

  Future<void> _showTransferVirmanDialog(List<AccountModel> accounts) async {
    if (accounts.length < 2) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _TransferVirmanDialog(accounts: accounts),
    );
    if (ok == true && mounted) {
      final s = ref.read(stringsProvider);
      AppSnackBar.showSuccess(
        context,
        s.trEn('Virman işlemi tamamlandı.', 'Transfer completed.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(dbRevisionProvider);
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;
    final accountsAsync = ref.watch(allAccountsProvider);
    final repo = ref.watch(erpRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.modCashBank),
        actions: [
          IconButton(
            tooltip: s.trEn('Tarih Filtresi', 'Date Filter'),
            onPressed: () async {
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now().add(const Duration(days: 30)),
                initialDateRange: _dateRange,
              );
              if (picked != null) setState(() => _dateRange = picked);
            },
            icon: Icon(
              Icons.date_range_rounded,
              color: _dateRange != null ? AppColors.primary : null,
            ),
          ),
          if (_dateRange != null)
            IconButton(
              onPressed: () => setState(() => _dateRange = null),
              icon: const Icon(Icons.filter_alt_off_rounded),
            ),
        ],
      ),
      body: accountsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Hata: $e')),
        data: (accounts) {
          double totalCash = 0;
          double totalBank = 0;
          for (final a in accounts) {
            if (a.isCash) {
              totalCash += a.balance;
            } else {
              totalBank += a.balance;
            }
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 108,
                      child: FintechKpiCard(
                        title: s.trEn('Toplam Kasa', 'Total Cash'),
                        value: AppFormatters.currency(totalCash, lang),
                        icon: Icons.payments_outlined,
                        accentColor: AppColors.emerald,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 108,
                      child: FintechKpiCard(
                        title: s.trEn('Toplam Banka', 'Total Bank'),
                        value: AppFormatters.currency(totalBank, lang),
                        icon: Icons.account_balance_outlined,
                        accentColor: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emeraldDark,
                    ),
                    onPressed: () =>
                        _showIncomeExpenseDialog(accounts, isIncome: true),
                    icon: const Icon(Icons.add_circle_outline, size: 17),
                    label: Text(s.trEn('Gelir Ekle', 'Add Income')),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.rose,
                    ),
                    onPressed: () =>
                        _showIncomeExpenseDialog(accounts, isIncome: false),
                    icon: const Icon(Icons.remove_circle_outline, size: 17),
                    label: Text(s.trEn('Gider Ekle', 'Add Expense')),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showTransferVirmanDialog(accounts),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: Text(s.trEn('Virman', 'Transfer')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _showAddAccountDialog(accounts.length),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(s.trEn('Hesap Ekle', 'New Account')),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                s.trEn('Kasa & Banka Hesapları', 'Cash & Bank Accounts'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              for (final acc in accounts)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: _selectedAccountId == acc.id
                          ? AppColors.primary
                          : Theme.of(context).dividerColor,
                      width: _selectedAccountId == acc.id ? 1.7 : 1,
                    ),
                  ),
                  child: ListTile(
                    onTap: () => setState(() {
                      _selectedAccountId =
                          _selectedAccountId == acc.id ? null : acc.id;
                    }),
                    leading: CircleAvatar(
                      backgroundColor:
                          (acc.isCash ? AppColors.emerald : AppColors.primary)
                              .withValues(alpha: 0.14),
                      child: Icon(
                        acc.isCash
                            ? Icons.point_of_sale_rounded
                            : Icons.account_balance_rounded,
                        color:
                            acc.isCash ? AppColors.emerald : AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      acc.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      acc.isCash
                          ? s.trEn('Nakit Kasa Hesabı', 'Cash Register')
                          : '${acc.bankName}${acc.iban.isNotEmpty ? "\n${acc.iban}" : ""}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    isThreeLine: acc.iban.isNotEmpty,
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppFormatters.currency(acc.balance, lang),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        if (acc.iban.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: acc.iban));
                              AppSnackBar.showInfo(
                                context,
                                s.trEn('IBAN kopyalandı.', 'IBAN copied.'),
                              );
                            },
                            child: Text(
                              s.trEn('IBAN Kopyala', 'Copy IBAN'),
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.trEn('Hesap Hareket Geçmişi', 'Transaction History'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (_selectedAccountId != null)
                    TextButton(
                      onPressed: () =>
                          setState(() => _selectedAccountId = null),
                      child: Text(s.trEn('Tüm Hesaplar', 'All Accounts')),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              FutureBuilder<List<AccountTransactionModel>>(
                future: repo.getAccountTransactions(
                  accountId: _selectedAccountId,
                  startDate: _dateRange?.start,
                  endDate: _dateRange?.end,
                ),
                builder: (ctx, txSnap) {
                  if (!txSnap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final txs = txSnap.data!;
                  if (txs.isEmpty) {
                    return EmptyStateView(
                      icon: Icons.swap_vert_rounded,
                      title: s.trEn('Hareket Yok', 'No Transactions'),
                      subtitle: s.trEn(
                        'Seçili tarih veya hesap için finansal hareket bulunamadı.',
                        'No financial movements found for the selected filter.',
                      ),
                    );
                  }
                  return Column(
                    children: txs
                        .map(
                          (tx) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                radius: 17,
                                backgroundColor: (tx.isInflow
                                        ? AppColors.emerald
                                        : AppColors.rose)
                                    .withValues(alpha: 0.14),
                                child: Icon(
                                  tx.isInflow
                                      ? Icons.south_west_rounded
                                      : Icons.north_east_rounded,
                                  size: 16,
                                  color: tx.isInflow
                                      ? AppColors.emerald
                                      : AppColors.rose,
                                ),
                              ),
                              title: Text(
                                '${tx.category} • ${tx.accountName ?? ""}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                '${tx.description}\n${AppFormatters.dateTime(tx.createdAt, lang)}',
                                style: const TextStyle(fontSize: 11.3),
                              ),
                              isThreeLine: true,
                              trailing: Text(
                                '${tx.isInflow ? "+" : "-"}${AppFormatters.currency(tx.amount, lang)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.8,
                                  color: tx.isInflow
                                      ? AppColors.emerald
                                      : AppColors.rose,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AddAccountDialog extends ConsumerStatefulWidget {
  const _AddAccountDialog();

  @override
  ConsumerState<_AddAccountDialog> createState() => _AddAccountDialogState();
}

class _AddAccountDialogState extends ConsumerState<_AddAccountDialog> {
  String _type = 'cash';
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _bankCtrl = TextEditingController();
  final TextEditingController _ibanCtrl = TextEditingController();
  final TextEditingController _balCtrl = TextEditingController(text: '0');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bankCtrl.dispose();
    _ibanCtrl.dispose();
    _balCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(s.trEn('Yeni Kasa / Banka Ekle', 'New Cash / Bank')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'cash',
                  label: Text(s.trEn('Kasa', 'Cash')),
                ),
                ButtonSegment(
                  value: 'bank',
                  label: Text(s.trEn('Banka', 'Bank')),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (sel) => setState(() => _type = sel.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: s.trEn('Hesap Adı *', 'Account Name *'),
              ),
            ),
            if (_type == 'bank') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _bankCtrl,
                decoration: InputDecoration(
                  labelText: s.trEn('Banka Adı', 'Bank Name'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ibanCtrl,
                decoration: const InputDecoration(labelText: 'IBAN'),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _balCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.trEn('Açılış Bakiyesi (₺)', 'Opening Balance'),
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
            if (_nameCtrl.text.trim().isEmpty) return;
            await ref.read(erpRepositoryProvider).saveAccount(
                  AccountModel(
                    type: _type,
                    name: _nameCtrl.text.trim(),
                    bankName: _bankCtrl.text.trim(),
                    iban: _ibanCtrl.text.trim(),
                    balance: AppFormatters.parseDouble(_balCtrl.text),
                    createdAt: DateTime.now(),
                  ),
                );
            if (context.mounted) Navigator.of(context).pop(true);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _IncomeExpenseDialog extends ConsumerStatefulWidget {
  final List<AccountModel> accounts;
  final int? initialAccountId;
  final bool isIncome;

  const _IncomeExpenseDialog({
    required this.accounts,
    this.initialAccountId,
    required this.isIncome,
  });

  @override
  ConsumerState<_IncomeExpenseDialog> createState() =>
      _IncomeExpenseDialogState();
}

class _IncomeExpenseDialogState extends ConsumerState<_IncomeExpenseDialog> {
  late int _accId;
  late List<String> _categories;
  late String _selectedCat;
  final TextEditingController _amtCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final s = ref.read(stringsProvider);
    _accId = widget.initialAccountId != null &&
            widget.accounts.any((a) => a.id == widget.initialAccountId)
        ? widget.initialAccountId!
        : widget.accounts.first.id!;
    _categories = widget.isIncome
        ? [
            s.trEn('Hizmet Geliri', 'Service Income'),
            s.trEn('Faiz / Kur Farkı', 'Interest / FX'),
            s.trEn('Diğer Gelir', 'Other Income'),
          ]
        : [
            s.trEn('Kira Gideri', 'Rent Expense'),
            s.trEn('Elektrik & İnternet', 'Utilities & Internet'),
            s.trEn('Personel Maaş', 'Staff Payroll'),
            s.trEn('Vergi & Muhasebe', 'Tax & Accounting'),
            s.trEn('Kargo & Lojistik', 'Shipping & Logistics'),
          ];
    _selectedCat = _categories.first;
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        widget.isIncome
            ? s.trEn('Gelir Kaydı Ekle', 'Record Income')
            : s.trEn('Gider Kaydı Ekle', 'Record Expense'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _accId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s.trEn('Hesap', 'Account'),
              ),
              items: widget.accounts
                  .map(
                    (a) => DropdownMenuItem<int>(
                      value: a.id!,
                      child: Text(a.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _accId = v);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _selectedCat,
              decoration: InputDecoration(
                labelText: s.trEn('Kategori', 'Category'),
              ),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedCat = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amtCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.trEn('Tutar (₺) *', 'Amount (₺) *'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              decoration: InputDecoration(
                labelText: s.trEn('Açıklama', 'Description'),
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
          style: FilledButton.styleFrom(
            backgroundColor:
                widget.isIncome ? AppColors.emeraldDark : AppColors.rose,
          ),
          onPressed: () async {
            final amt = AppFormatters.parseDouble(_amtCtrl.text);
            if (amt <= 0) return;
            await ref
                .read(erpRepositoryProvider)
                .recordIncomeOrExpenseTransaction(
                  accountId: _accId,
                  isIncome: widget.isIncome,
                  category: _selectedCat,
                  amount: amt,
                  description: _descCtrl.text,
                );
            if (context.mounted) Navigator.of(context).pop(true);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _TransferVirmanDialog extends ConsumerStatefulWidget {
  final List<AccountModel> accounts;

  const _TransferVirmanDialog({required this.accounts});

  @override
  ConsumerState<_TransferVirmanDialog> createState() =>
      _TransferVirmanDialogState();
}

class _TransferVirmanDialogState extends ConsumerState<_TransferVirmanDialog> {
  late int _fromId;
  late int _toId;
  final TextEditingController _amtCtrl = TextEditingController();
  late final TextEditingController _descCtrl;

  @override
  void initState() {
    super.initState();
    final s = ref.read(stringsProvider);
    _fromId = widget.accounts[0].id!;
    _toId = widget.accounts[1].id!;
    _descCtrl = TextEditingController(
      text: s.trEn('Gün Sonu Kasa-Banka Virmanı', 'Cash to Bank Transfer'),
    );
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(s.trEn('Hesaplar Arası Virman', 'Account Transfer')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _fromId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s.trEn('Çıkış Hesabı (Kaynak)', 'From Account'),
              ),
              items: widget.accounts
                  .map(
                    (a) => DropdownMenuItem<int>(
                      value: a.id!,
                      child: Text(a.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _fromId = v);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _toId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s.trEn('Giriş Hesabı (Hedef)', 'To Account'),
              ),
              items: widget.accounts
                  .map(
                    (a) => DropdownMenuItem<int>(
                      value: a.id!,
                      child: Text(a.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _toId = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amtCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.trEn('Virman Tutarı (₺) *', 'Transfer Amount *'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              decoration: InputDecoration(
                labelText: s.trEn('Açıklama', 'Description'),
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
            if (_fromId == _toId) {
              AppSnackBar.showError(
                context,
                s.trEn(
                  'Kaynak ve hedef hesap farklı olmalıdır!',
                  'Source and destination accounts must differ!',
                ),
              );
              return;
            }
            final amt = AppFormatters.parseDouble(_amtCtrl.text);
            if (amt <= 0) return;
            await ref
                .read(erpRepositoryProvider)
                .transferBetweenAccountsTransaction(
                  fromAccountId: _fromId,
                  toAccountId: _toId,
                  amount: amt,
                  description: _descCtrl.text,
                );
            if (context.mounted) Navigator.of(context).pop(true);
          },
          child: Text(s.confirm),
        ),
      ],
    );
  }
}

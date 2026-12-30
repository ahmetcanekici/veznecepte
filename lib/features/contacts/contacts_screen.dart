import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/contact_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../subscription/paywall_screen.dart';
import 'contact_detail_screen.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _search = '';
  String _filter = 'all'; // 'all', 'customer', 'supplier', 'receivable', 'overdue'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAddContact() async {
    final canAdd = await PaywallGate.ensureContactCapacity(context, ref);
    if (!canAdd || !mounted) return;
    await showContactFormSheet(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final role = settings.activeRole;
    final lang = settings.language;
    final s = ref.watch(stringsProvider);
    final contactsAsync = ref.watch(allContactsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          role.isStaff
              ? s.trEn('Müşteri Rehberi', 'Customers')
              : s.trEn('Cari (Müşteri & Tedarikçi)', 'Contacts & Ledger'),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_contact_add',
        onPressed: _handleAddContact,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(s.trEn('Yeni Cari', 'New Contact')),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            color: Theme.of(context).appBarTheme.backgroundColor,
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: s.trEn(
                      'Ad, ünvan, telefon veya vergi no ara...',
                      'Search name, phone, or tax ID...',
                    ),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _search = '');
                            },
                            icon: const Icon(Icons.clear_rounded),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: Text(s.all),
                        selected: _filter == 'all',
                        onSelected: (_) => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(s.trEn('Müşteriler', 'Customers')),
                        selected: _filter == 'customer',
                        onSelected: (_) => setState(() => _filter = 'customer'),
                      ),
                      if (role.isAdmin) ...[
                        const SizedBox(width: 8),
                        FilterChip(
                          label: Text(s.trEn('Tedarikçiler', 'Suppliers')),
                          selected: _filter == 'supplier',
                          onSelected: (_) =>
                              setState(() => _filter = 'supplier'),
                        ),
                      ],
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(s.trEn('Alacaklılar', 'Receivables')),
                        selected: _filter == 'receivable',
                        onSelected: (_) =>
                            setState(() => _filter = 'receivable'),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        avatar: const Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: AppColors.rose,
                        ),
                        label: Text(s.trEn('Vadesi Geçmiş', 'Overdue')),
                        selected: _filter == 'overdue',
                        onSelected: (_) => setState(() => _filter = 'overdue'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: contactsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Hata: $e')),
              data: (contacts) {
                final filtered = contacts.where((c) {
                  if (role.isStaff && !c.isCustomer) return false;
                  if (_filter == 'customer' && !c.isCustomer) return false;
                  if (_filter == 'supplier' && !c.isSupplier) return false;
                  if (_filter == 'receivable' && !c.hasReceivable) return false;
                  if (_filter == 'overdue' && !c.isOverdue) return false;
                  if (_search.trim().isNotEmpty) {
                    final q = _search.trim().toLowerCase();
                    if (!c.name.toLowerCase().contains(q) &&
                        !c.phone.contains(q) &&
                        !c.taxNo.contains(q)) {
                      return false;
                    }
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.people_outline_rounded,
                    title: s.trEn('Cari Bulunamadı', 'No Contacts Found'),
                    subtitle: s.trEn(
                      'Yeni müşteri veya tedarikçi ekleyerek alacak/borç takibine başlayın.',
                      'Add a customer or supplier to track receivables and payables.',
                    ),
                    actionLabel: s.trEn('Yeni Cari Ekle', 'Add Contact'),
                    onAction: _handleAddContact,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final c = filtered[idx];
                    final balColor = c.hasReceivable
                        ? (c.isOverdue ? AppColors.rose : AppColors.emerald)
                        : (c.hasPayable
                            ? AppColors.amber
                            : AppColors.lightSubtext);

                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ContactDetailScreen(contactId: c.id!),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: (c.isSupplier && !c.isCustomer
                                        ? AppColors.secondary
                                        : AppColors.primary)
                                    .withValues(alpha: 0.14),
                                child: Icon(
                                  c.isSupplier && !c.isCustomer
                                      ? Icons.local_shipping_outlined
                                      : Icons.business_center_outlined,
                                  color: c.isSupplier && !c.isCustomer
                                      ? AppColors.secondary
                                      : AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        StatusPill(
                                          label: c.type == 'supplier'
                                              ? s.trEn('Tedarikçi', 'Supplier')
                                              : s.trEn('Müşteri', 'Customer'),
                                          color: c.type == 'supplier'
                                              ? AppColors.secondary
                                              : AppColors.primary,
                                        ),
                                        if (c.isOverdue)
                                          StatusPill(
                                            label: s.trEn(
                                              '${c.overdueDays()} Gün Gecikme',
                                              '${c.overdueDays()}d Overdue',
                                            ),
                                            color: AppColors.rose,
                                            icon: Icons.warning_amber_rounded,
                                          ),
                                      ],
                                    ),
                                    if (c.phone.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        c.phone,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.lightSubtext,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    AppFormatters.currency(
                                      c.balance.abs(),
                                      lang,
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: balColor,
                                    ),
                                  ),
                                  Text(
                                    c.hasReceivable
                                        ? s.trEn('Alacaklıyız', 'Receivable')
                                        : (c.hasPayable
                                            ? s.trEn('Borçluyuz', 'Payable')
                                            : s.trEn('Kapalı', 'Settled')),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: balColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showContactFormSheet(
  BuildContext context,
  WidgetRef ref, {
  ContactModel? existing,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ContactFormSheet(existing: existing),
  );
}

class _ContactFormSheet extends ConsumerStatefulWidget {
  final ContactModel? existing;

  const _ContactFormSheet({this.existing});

  @override
  ConsumerState<_ContactFormSheet> createState() => _ContactFormSheetState();
}

class _ContactFormSheetState extends ConsumerState<_ContactFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _type;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _termCtrl;
  late final TextEditingController _balanceCtrl;
  bool _kvkk = true;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? 'customer';
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _taxCtrl = TextEditingController(text: e?.taxNo ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _termCtrl = TextEditingController(
      text: (e?.paymentTermDays ?? 15).toString(),
    );
    _balanceCtrl = TextEditingController(
      text: (e?.balance ?? 0.0).toStringAsFixed(2),
    );
    _kvkk = e?.kvkkConsent ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _taxCtrl.dispose();
    _addressCtrl.dispose();
    _termCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final isStaff = ref.watch(appSettingsProvider).activeRole.isStaff;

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
                          ? s.trEn('Yeni Cari Kartı', 'New Contact Card')
                          : s.trEn('Cari Kartını Düzenle', 'Edit Contact'),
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
              if (!isStaff) ...[
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'customer',
                      label: Text(s.trEn('Müşteri', 'Customer')),
                    ),
                    ButtonSegment(
                      value: 'supplier',
                      label: Text(s.trEn('Tedarikçi', 'Supplier')),
                    ),
                    ButtonSegment(
                      value: 'both',
                      label: Text(s.trEn('Her İkisi', 'Both')),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (sel) =>
                      setState(() => _type = sel.first),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: s.trEn('Ad Soyad / Firma Ünvanı *', 'Name / Title *'),
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? s.trEn('Ad/Ünvan zorunludur', 'Name is required')
                    : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: s.trEn('Telefon', 'Phone'),
                        prefixIcon: const Icon(Icons.phone_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _taxCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: s.trEn('Vergi / TCKN', 'Tax ID'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: s.trEn('E-posta', 'Email'),
                  prefixIcon: const Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _addressCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: s.trEn('Adres', 'Address'),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _termCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: s.trEn('Vade Günü', 'Payment Term (Days)'),
                      ),
                    ),
                  ),
                  if (widget.existing == null && !isStaff) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _balanceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.trEn(
                            'Açılış Bakiyesi (+Alacak)',
                            'Opening Balance',
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  s.trEn(
                    'KVKK & İYS Ticari İleti Onayı Mevcut',
                    'KVKK / Commercial SMS Opt-in',
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
                value: _kvkk,
                onChanged: (v) => setState(() => _kvkk = v),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final term = int.tryParse(_termCtrl.text.trim()) ?? 15;
                  final bal = widget.existing != null
                      ? widget.existing!.balance
                      : AppFormatters.parseDouble(_balanceCtrl.text);

                  final model = ContactModel(
                    id: widget.existing?.id,
                    type: isStaff ? 'customer' : _type,
                    name: _nameCtrl.text.trim(),
                    phone: _phoneCtrl.text.trim(),
                    email: _emailCtrl.text.trim(),
                    taxNo: _taxCtrl.text.trim(),
                    address: _addressCtrl.text.trim(),
                    paymentTermDays: term,
                    balance: bal,
                    oldestUnpaidDueDate: widget.existing?.oldestUnpaidDueDate ??
                        (bal > 0.01
                            ? DateTime.now().add(Duration(days: term))
                            : null),
                    kvkkConsent: _kvkk,
                    isWalkIn: widget.existing?.isWalkIn ?? false,
                    createdAt: widget.existing?.createdAt ?? DateTime.now(),
                  );

                  await ref.read(erpRepositoryProvider).saveContact(model);
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  AppSnackBar.showSuccess(
                    context,
                    s.trEn('Cari kaydedildi.', 'Contact saved.'),
                  );
                },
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

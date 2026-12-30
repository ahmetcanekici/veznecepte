import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/account_model.dart';
import '../../data/models/check_model.dart';
import '../../data/models/contact_model.dart';
import '../../data/repositories/erp_repository.dart';

class ChecksScreen extends ConsumerStatefulWidget {
  const ChecksScreen({super.key});

  @override
  ConsumerState<ChecksScreen> createState() => _ChecksScreenState();
}

class _ChecksScreenState extends ConsumerState<ChecksScreen> {
  String _typeFilter = 'all';
  String _statusFilter = 'all';

  static const _statuses = [
    'portfolio',
    'in_collection',
    'paid',
    'endorsed',
    'bounced',
  ];

  Color _statusColor(String status) {
    return switch (status) {
      'portfolio' => AppColors.primary,
      'in_collection' => AppColors.amber,
      'paid' => AppColors.emerald,
      'endorsed' => AppColors.violet,
      'bounced' => AppColors.rose,
      _ => AppColors.lightSubtext,
    };
  }

  Future<void> _showAddCheckSheet(
    List<ContactModel> contacts,
    List<AccountModel> accounts,
  ) async {
    final cleanContacts = contacts.where((c) => !c.isWalkIn).toList();
    if (cleanContacts.isEmpty) return;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AddCheckBottomSheet(
        contacts: cleanContacts,
        accounts: accounts,
      ),
    );

    if (created == true && mounted) {
      final s = ref.read(stringsProvider);
      AppSnackBar.showSuccess(
        context,
        s.trEn('Çek/Senet kaydedildi.', 'Check/Note saved.'),
      );
    }
  }

  Future<void> _showUpdateStatusDialog(
    CheckNoteModel check,
    List<AccountModel> accounts,
  ) async {
    final nextStatus = await showDialog<String>(
      context: context,
      builder: (_) => _UpdateCheckStatusDialog(
        check: check,
        accounts: accounts,
      ),
    );

    if (nextStatus != null && mounted) {
      final s = ref.read(stringsProvider);
      AppSnackBar.showSuccess(
        context,
        nextStatus == 'paid' && !check.isPaid
            ? s.trEn(
                'Çek ödendi olarak işaretlendi ve Kasa/Banka hesabına işlendi!',
                'Check marked Paid and settled into Cash/Bank account!',
              )
            : s.trEn('Çek durumu güncellendi.', 'Check status updated.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;
    final checksAsync = ref.watch(allChecksProvider);
    final contacts =
        ref.watch(allContactsProvider).asData?.value ?? <ContactModel>[];
    final accounts =
        ref.watch(allAccountsProvider).asData?.value ?? <AccountModel>[];

    return Scaffold(
      appBar: AppBar(title: Text(s.modChecks)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_checks_add',
        onPressed: () => _showAddCheckSheet(contacts, accounts),
        icon: const Icon(Icons.add_rounded),
        label: Text(s.trEn('Çek / Senet Ekle', 'Add Check / Note')),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            color: Theme.of(context).appBarTheme.backgroundColor,
            child: Column(
              children: [
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'all', label: Text(s.all)),
                    ButtonSegment(
                      value: 'received',
                      label: Text(s.trEn('Alınan', 'Received')),
                    ),
                    ButtonSegment(
                      value: 'issued',
                      label: Text(s.trEn('Verilen', 'Issued')),
                    ),
                  ],
                  selected: {_typeFilter},
                  onSelectionChanged: (sel) =>
                      setState(() => _typeFilter = sel.first),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: Text(s.all),
                        selected: _statusFilter == 'all',
                        onSelected: (_) =>
                            setState(() => _statusFilter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      for (final st in _statuses)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(s.checkStatusLabel(st)),
                            selected: _statusFilter == st,
                            onSelected: (_) =>
                                setState(() => _statusFilter = st),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: checksAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Hata: $e')),
              data: (checks) {
                final filtered = checks.where((c) {
                  if (_typeFilter != 'all' && c.type != _typeFilter) {
                    return false;
                  }
                  if (_statusFilter != 'all' && c.status != _statusFilter) {
                    return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.request_quote_outlined,
                    title: s.trEn('Çek / Senet Bulunamadı', 'No Checks Found'),
                    subtitle: s.trEn(
                      'Yeni alınan veya verilen çek/senet kaydı ekleyebilirsiniz.',
                      'Add a received or issued check/promissory note to track maturity.',
                    ),
                    actionLabel: s.trEn('Yeni Çek Ekle', 'Add Check'),
                    onAction: () => _showAddCheckSheet(contacts, accounts),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final chk = filtered[idx];
                    final stCol = _statusColor(chk.status);

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusPill(
                                  label: chk.isReceived
                                      ? s.trEn('Alınan', 'Received')
                                      : s.trEn('Verilen', 'Issued'),
                                  color: chk.isReceived
                                      ? AppColors.emerald
                                      : AppColors.rose,
                                ),
                                const SizedBox(width: 6),
                                StatusPill(
                                  label: s.checkStatusLabel(chk.status),
                                  color: stCol,
                                ),
                                const Spacer(),
                                Text(
                                  AppFormatters.currency(chk.amount, lang),
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${chk.checkNo} • ${chk.bankName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${s.trEn("Cari", "Party")}: ${chk.contactName ?? "-"} • '
                              '${s.trEn("Vade", "Due")}: ${AppFormatters.date(chk.dueDate, lang)}',
                              style: const TextStyle(
                                fontSize: 12.2,
                                color: AppColors.lightSubtext,
                              ),
                            ),
                            if (chk.settledAccountName != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${s.trEn("İşlenen Hesap", "Settled Into")}: ${chk.settledAccountName}',
                                  style: const TextStyle(
                                    fontSize: 11.8,
                                    color: AppColors.emerald,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () =>
                                      _showUpdateStatusDialog(chk, accounts),
                                  icon: const Icon(
                                    Icons.published_with_changes_rounded,
                                    size: 17,
                                  ),
                                  label: Text(
                                    s.trEn('Durum Değiştir', 'Change Status'),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () async {
                                    final ok = await showConfirmDeleteDialog(
                                      context,
                                      strings: s,
                                      title:
                                          s.trEn('Kaydı Sil', 'Delete Check'),
                                      message: s.trEn(
                                        '${chk.checkNo} kaydını silmek istiyor musunuz?',
                                        'Delete ${chk.checkNo}?',
                                      ),
                                    );
                                    if (!ok || !context.mounted) return;
                                    await ref
                                        .read(erpRepositoryProvider)
                                        .deleteCheckNote(chk.id!);
                                  },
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

class _AddCheckBottomSheet extends ConsumerStatefulWidget {
  final List<ContactModel> contacts;
  final List<AccountModel> accounts;

  const _AddCheckBottomSheet({
    required this.contacts,
    required this.accounts,
  });

  @override
  ConsumerState<_AddCheckBottomSheet> createState() =>
      _AddCheckBottomSheetState();
}

class _AddCheckBottomSheetState extends ConsumerState<_AddCheckBottomSheet> {
  static const _statuses = [
    'portfolio',
    'in_collection',
    'paid',
    'endorsed',
    'bounced',
  ];

  String _type = 'received';
  String _docKind = 'check';
  String _status = 'portfolio';
  late int _contactId;
  int? _settledAccountId;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));

  late final TextEditingController _noCtrl;
  final TextEditingController _bankCtrl =
      TextEditingController(text: 'Garanti BBVA');
  final TextEditingController _amtCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _contactId = widget.contacts.first.id!;
    _settledAccountId =
        widget.accounts.isNotEmpty ? widget.accounts.first.id : null;
    _noCtrl = TextEditingController(
      text:
          'ÇK-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
  }

  @override
  void dispose() {
    _noCtrl.dispose();
    _bankCtrl.dispose();
    _amtCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;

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
            Text(
              s.trEn('Yeni Çek / Senet Kaydı', 'New Check / Promissory Note'),
              style: const TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'received',
                        label: Text(s.trEn('Alınan', 'Received')),
                      ),
                      ButtonSegment(
                        value: 'issued',
                        label: Text(s.trEn('Verilen', 'Issued')),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (sel) =>
                        setState(() => _type = sel.first),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'check',
                        label: Text(s.trEn('Çek', 'Check')),
                      ),
                      ButtonSegment(
                        value: 'promissory',
                        label: Text(s.trEn('Senet', 'Note')),
                      ),
                    ],
                    selected: {_docKind},
                    onSelectionChanged: (sel) =>
                        setState(() => _docKind = sel.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _contactId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s.trEn('Cari (Müşteri / Tedarikçi)', 'Contact'),
              ),
              items: widget.contacts
                  .map(
                    (c) => DropdownMenuItem<int>(
                      value: c.id!,
                      child: Text(c.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _contactId = v);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _noCtrl,
                    decoration: InputDecoration(
                      labelText: s.trEn('Çek / Senet No *', 'Document No *'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _bankCtrl,
                    decoration: InputDecoration(
                      labelText: s.trEn('Banka Adı', 'Bank Name'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: s.trEn('Tutar (₺) *', 'Amount (₺) *'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: InputDecoration(
                      labelText: s.trEn('Durum', 'Status'),
                    ),
                    items: _statuses
                        .map(
                          (st) => DropdownMenuItem(
                            value: st,
                            child: Text(s.checkStatusLabel(st)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _status = v);
                    },
                  ),
                ),
              ],
            ),
            if (_status == 'paid' && widget.accounts.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _settledAccountId,
                decoration: InputDecoration(
                  labelText: s.trEn(
                    'İşlenecek Kasa / Banka Hesabı',
                    'Settlement Account',
                  ),
                ),
                items: widget.accounts
                    .map(
                      (a) => DropdownMenuItem<int>(
                        value: a.id!,
                        child: Text(a.name),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _settledAccountId = v),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dueDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                );
                if (picked != null && mounted) {
                  setState(() => _dueDate = picked);
                }
              },
              icon: const Icon(Icons.event_rounded),
              label: Text(
                '${s.trEn("Vade Tarihi", "Due Date")}: ${AppFormatters.date(_dueDate, lang)}',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: s.trEn('Not / Açıklama', 'Notes'),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                final amt = AppFormatters.parseDouble(_amtCtrl.text);
                if (amt <= 0 || _noCtrl.text.trim().isEmpty) return;
                await ref.read(erpRepositoryProvider).createCheckNote(
                      CheckNoteModel(
                        type: _type,
                        documentKind: _docKind,
                        checkNo: _noCtrl.text.trim(),
                        bankName: _bankCtrl.text.trim(),
                        contactId: _contactId,
                        settledAccountId:
                            _status == 'paid' ? _settledAccountId : null,
                        amount: amt,
                        issueDate: DateTime.now(),
                        dueDate: _dueDate,
                        status: _status,
                        notes: _notesCtrl.text.trim(),
                        createdAt: DateTime.now(),
                      ),
                    );
                if (context.mounted) Navigator.of(context).pop(true);
              },
              icon: const Icon(Icons.check_rounded),
              label: Text(s.save),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateCheckStatusDialog extends ConsumerStatefulWidget {
  final CheckNoteModel check;
  final List<AccountModel> accounts;

  const _UpdateCheckStatusDialog({
    required this.check,
    required this.accounts,
  });

  @override
  ConsumerState<_UpdateCheckStatusDialog> createState() =>
      _UpdateCheckStatusDialogState();
}

class _UpdateCheckStatusDialogState
    extends ConsumerState<_UpdateCheckStatusDialog> {
  static const _statuses = [
    'portfolio',
    'in_collection',
    'paid',
    'endorsed',
    'bounced',
  ];

  late String _nextStatus;
  int? _targetAccId;

  @override
  void initState() {
    super.initState();
    _nextStatus = widget.check.status;
    _targetAccId = widget.check.settledAccountId ??
        (widget.accounts.isNotEmpty ? widget.accounts.first.id : null);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;
    final check = widget.check;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        '${check.checkNo} • ${s.trEn("Durum Yönetimi", "Update Status")}',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${check.contactName ?? ""} • ${AppFormatters.currency(check.amount, lang)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _nextStatus,
              decoration: InputDecoration(
                labelText: s.trEn('Yeni Durum', 'New Status'),
              ),
              items: _statuses
                  .map(
                    (st) => DropdownMenuItem(
                      value: st,
                      child: Text(s.checkStatusLabel(st)),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _nextStatus = v);
              },
            ),
            if (_nextStatus == 'paid' && !check.isPaid) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.emerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  check.isReceived
                      ? s.trEn(
                          'Çek tutarı seçilen Kasa/Banka hesabına otomatik tahsilat (+) olarak işlenecektir.',
                          'Amount will automatically be credited (+) to the selected Cash/Bank account.',
                        )
                      : s.trEn(
                          'Verilen çek tutarı seçilen Kasa/Banka hesabından otomatik ödeme (-) olarak düşülecektir.',
                          'Issued check amount will automatically be debited (-) from the selected account.',
                        ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.emeraldDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _targetAccId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: s.trEn(
                    'Tahsil / Ödeme Hesabı *',
                    'Target Cash / Bank Account *',
                  ),
                ),
                items: widget.accounts
                    .map(
                      (a) => DropdownMenuItem<int>(
                        value: a.id!,
                        child: Text(
                          '${a.name} (${AppFormatters.currency(a.balance, lang)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _targetAccId = v),
              ),
            ],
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
            await ref
                .read(erpRepositoryProvider)
                .updateCheckStatusTransaction(
                  checkId: check.id!,
                  newStatus: _nextStatus,
                  targetAccountId: _targetAccId,
                );
            if (context.mounted) Navigator.of(context).pop(_nextStatus);
          },
          child: Text(s.confirm),
        ),
      ],
    );
  }
}

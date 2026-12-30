import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/account_model.dart';
import '../../data/models/contact_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../../data/services/pdf_report_service.dart';
import '../../data/services/sms_service.dart';
import '../subscription/paywall_screen.dart';
import 'contacts_screen.dart';

class ContactDetailScreen extends ConsumerWidget {
  final int contactId;

  const ContactDetailScreen({super.key, required this.contactId});

  Future<void> _callPhone(BuildContext context, String phone) async {
    if (phone.trim().isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
    try {
      await launchUrl(uri);
    } catch (_) {}
  }

  Future<void> _sendQuickSms(
    BuildContext context,
    WidgetRef ref,
    ContactModel contact,
  ) async {
    final s = ref.read(stringsProvider);
    final lang = ref.read(appSettingsProvider).language;
    final defaultMsg = SmsService.renderTemplate(
      template: s.trEn(
        'Sayın {ad}, cari hesabınızdaki {bakiye} bakiyenizi hatırlatır, iyi çalışmalar dileriz. - VezneCepte',
        'Dear {name}, friendly reminder regarding your open balance of {balance}. - VezneCepte',
      ),
      contact: contact,
      lang: lang,
    );

    await SmsService.launchDeviceSms(
      contact: contact,
      message: defaultMsg,
      campaignType: contact.isOverdue ? 'overdue' : 'bulk',
      repository: ref.read(erpRepositoryProvider),
    );
    if (context.mounted) {
      AppSnackBar.showSuccess(
        context,
        s.trEn(
          'SMS uygulaması başlatıldı ve log kaydedildi.',
          'SMS composer opened and logged.',
        ),
      );
    }
  }

  Future<void> _showCollectionOrPaymentSheet(
    BuildContext context,
    WidgetRef ref,
    ContactModel contact,
    bool isCollection,
  ) async {
    final s = ref.read(stringsProvider);
    final accounts = await ref.read(erpRepositoryProvider).getAccounts();
    if (accounts.isEmpty || !context.mounted) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _CollectionOrPaymentDialog(
        contact: contact,
        accounts: accounts,
        isCollection: isCollection,
      ),
    );

    if (ok == true && context.mounted) {
      AppSnackBar.showSuccess(
        context,
        s.trEn(
          'Cari ve Kasa/Banka bakiyesi güncellendi.',
          'Contact and Cash/Bank balances updated.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(dbRevisionProvider);
    final settings = ref.watch(appSettingsProvider);
    final role = settings.activeRole;
    final lang = settings.language;
    final s = ref.watch(stringsProvider);
    final repo = ref.watch(erpRepositoryProvider);

    return FutureBuilder(
      future: Future.wait([
        repo.getContactById(contactId),
        repo.getContactTransactions(contactId),
      ]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final contact = snap.data![0] as ContactModel?;
        final txs = snap.data![1] as List<ContactTransactionModel>;

        if (contact == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(s.trEn('Cari bulunamadı', 'Not found'))),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(contact.name),
            actions: [
              if (!contact.isWalkIn)
                IconButton(
                  tooltip: s.edit,
                  onPressed: () =>
                      showContactFormSheet(context, ref, existing: contact),
                  icon: const Icon(Icons.edit_outlined),
                ),
              if (!contact.isWalkIn && role.canDeleteRecords)
                IconButton(
                  tooltip: s.delete,
                  onPressed: () async {
                    final confirm = await showConfirmDeleteDialog(
                      context,
                      strings: s,
                      title: s.trEn('Cariyi Sil', 'Delete Contact'),
                      message: s.trEn(
                        '"${contact.name}" kaydını silmek istediğinize emin misiniz?',
                        'Delete "${contact.name}"?',
                      ),
                    );
                    if (!confirm || !context.mounted) return;
                    try {
                      await repo.deleteContact(contact.id!);
                      if (context.mounted) Navigator.of(context).pop();
                    } on StateError catch (_) {
                      if (context.mounted) {
                        AppSnackBar.showError(
                          context,
                          s.trEn(
                            'Fatura veya çek hareketi olan cari silinemez!',
                            'Cannot delete contact with existing invoices or checks!',
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.rose,
                  ),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Summary Balance Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.trEn('Güncel Cari Bakiye', 'Current Net Balance'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.lightSubtext,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (contact.isOverdue)
                            StatusPill(
                              label: s.trEn(
                                '${contact.overdueDays()} Gün Vadesi Geçmiş',
                                '${contact.overdueDays()} Days Overdue',
                              ),
                              color: AppColors.rose,
                              icon: Icons.warning_amber_rounded,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppFormatters.currency(contact.balance, lang),
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: contact.hasReceivable
                              ? AppColors.emerald
                              : (contact.hasPayable
                                  ? AppColors.rose
                                  : AppColors.primary),
                        ),
                      ),
                      if (contact.taxNo.isNotEmpty ||
                          contact.address.isNotEmpty) ...[
                        const Divider(height: 22),
                        if (contact.taxNo.isNotEmpty)
                          Text(
                            '${s.trEn("Vergi/TCKN", "Tax ID")}: ${contact.taxNo} • ${s.trEn("Vade", "Term")}: ${contact.paymentTermDays} ${s.trEn("gün", "days")}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        if (contact.address.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              contact.address,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.lightSubtext,
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 14),
                      // Quick Action Buttons: Tahsilat, Ödeme, Ara, SMS, PDF Ekstre
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.emeraldDark,
                            ),
                            onPressed: () => _showCollectionOrPaymentSheet(
                              context,
                              ref,
                              contact,
                              true,
                            ),
                            icon: const Icon(
                              Icons.south_west_rounded,
                              size: 17,
                            ),
                            label: Text(s.trEn('Tahsilat Al', 'Collect')),
                          ),
                          if (role.isAdmin)
                            FilledButton.tonalIcon(
                              onPressed: () => _showCollectionOrPaymentSheet(
                                context,
                                ref,
                                contact,
                                false,
                              ),
                              icon: const Icon(
                                Icons.north_east_rounded,
                                size: 17,
                              ),
                              label: Text(s.trEn('Ödeme Yap', 'Pay')),
                            ),
                          if (contact.phone.isNotEmpty) ...[
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _callPhone(context, contact.phone),
                              icon: const Icon(Icons.call_outlined, size: 17),
                              label: Text(s.trEn('Ara', 'Call')),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _sendQuickSms(context, ref, contact),
                              icon: const Icon(Icons.sms_outlined, size: 17),
                              label: const Text('SMS'),
                            ),
                          ],
                          OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await PaywallGate.ensureProFeature(
                                context,
                                ref,
                                featureNameTr: 'PDF Cari Ekstre',
                                featureNameEn: 'PDF Account Statement',
                              );
                              if (!ok || !context.mounted) return;
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PdfDocumentPreviewScreen(
                                    title: s.trEn(
                                      'PDF Cari Ekstre',
                                      'PDF Statement',
                                    ),
                                    pdfFileName:
                                        'ekstre_${contact.id ?? 0}.pdf',
                                    buildBytes: () =>
                                        PdfReportService.buildContactStatementPdf(
                                          contact: contact,
                                          transactions: txs,
                                          lang: lang,
                                          company: settings.companyProfile,
                                        ),
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 17,
                              color: AppColors.primary,
                            ),
                            label: Text(s.trEn('PDF Ekstre', 'PDF Statement')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                s.trEn(
                  'Cari Hesap Hareketleri (${txs.length})',
                  'Account Ledger Movements (${txs.length})',
                ),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (txs.isEmpty)
                EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: s.trEn('Hareket Yok', 'No Ledger Entries'),
                  subtitle: s.trEn(
                    'Bu cari için henüz vadeli işlem veya tahsilat kaydı bulunmuyor.',
                    'No credit invoices or collections recorded for this contact yet.',
                  ),
                )
              else
                for (final tx in txs)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: (tx.type == 'collection' ||
                                    tx.type == 'credit'
                                ? AppColors.emerald
                                : AppColors.amber)
                            .withValues(alpha: 0.14),
                        child: Icon(
                          tx.type == 'collection'
                              ? Icons.payments_outlined
                              : Icons.description_outlined,
                          size: 19,
                          color: tx.type == 'collection' || tx.type == 'credit'
                              ? AppColors.emerald
                              : AppColors.amber,
                        ),
                      ),
                      title: Text(
                        tx.description,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        '${AppFormatters.dateTime(tx.createdAt, lang)}'
                        '${tx.accountName != null ? " • ${tx.accountName}" : ""}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            AppFormatters.currency(tx.amount, lang),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.8,
                            ),
                          ),
                          Text(
                            '${s.trEn("Bakiye", "Bal")}: ${AppFormatters.currency(tx.balanceAfter, lang)}',
                            style: const TextStyle(
                              fontSize: 10.8,
                              color: AppColors.lightSubtext,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _CollectionOrPaymentDialog extends ConsumerStatefulWidget {
  final ContactModel contact;
  final List<AccountModel> accounts;
  final bool isCollection;

  const _CollectionOrPaymentDialog({
    required this.contact,
    required this.accounts,
    required this.isCollection,
  });

  @override
  ConsumerState<_CollectionOrPaymentDialog> createState() =>
      _CollectionOrPaymentDialogState();
}

class _CollectionOrPaymentDialogState
    extends ConsumerState<_CollectionOrPaymentDialog> {
  late int _selectedAccId;
  late final TextEditingController _amtCtrl;
  late final TextEditingController _descCtrl;

  @override
  void initState() {
    super.initState();
    final s = ref.read(stringsProvider);
    _selectedAccId = widget.accounts.first.id!;
    _amtCtrl = TextEditingController(
      text: widget.contact.balance.abs() > 0
          ? widget.contact.balance.abs().toStringAsFixed(2)
          : '',
    );
    _descCtrl = TextEditingController(
      text: widget.isCollection
          ? s.trEn('Cari Hesap Tahsilatı', 'Customer Collection')
          : s.trEn('Tedarikçi Cari Ödemesi', 'Supplier Payment'),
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
      title: Text(
        widget.isCollection
            ? s.trEn('Tahsilat Al', 'Record Collection')
            : s.trEn('Ödeme Yap', 'Record Payment'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _selectedAccId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: s.trEn('Kasa / Banka Hesabı', 'Cash / Bank'),
              ),
              items: widget.accounts
                  .map(
                    (AccountModel a) => DropdownMenuItem<int>(
                      value: a.id!,
                      child: Text(
                        '${a.name} (${a.isCash ? s.trEn("Kasa", "Cash") : a.bankName})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedAccId = v);
              },
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 12),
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
            final amt = AppFormatters.parseDouble(_amtCtrl.text, 0);
            if (amt <= 0) return;
            await ref
                .read(erpRepositoryProvider)
                .recordContactCollectionOrPaymentTransaction(
                  contactId: widget.contact.id!,
                  accountId: _selectedAccId,
                  isCollection: widget.isCollection,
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

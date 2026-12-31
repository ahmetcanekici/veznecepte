import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/contact_model.dart';
import '../../data/repositories/erp_repository.dart';
import '../../data/services/sms_service.dart';

class SmsAutomationScreen extends ConsumerStatefulWidget {
  const SmsAutomationScreen({super.key});

  @override
  ConsumerState<SmsAutomationScreen> createState() =>
      _SmsAutomationScreenState();
}

class _SmsAutomationScreenState extends ConsumerState<SmsAutomationScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Tab 1: Overdue Receivables
  int _minOverdueDays = 1; // 1+, 7+, 15+, 30+
  final Set<int> _selectedOverdueIds = {};
  late final TextEditingController _overdueTemplateCtrl;
  bool _overdueKvkkConfirmed = true;

  // Tab 2: Bulk Campaign
  final Set<int> _selectedCampaignIds = {};
  late final TextEditingController _campaignTemplateCtrl;
  bool _campaignKvkkConfirmed = true;

  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    final isTr = ref.read(appSettingsProvider).language.isTr;
    _overdueTemplateCtrl = TextEditingController(
      text: isTr
          ? 'Sayın {ad}, cari hesabınızdaki {bakiye} tutarındaki ödemenizin vadesi {gecikme_gunu} gün geçmiştir. Ödeme yaptıysanız dikkate almayınız. - VezneCepte'
          : 'Dear {ad}, your open balance of {bakiye} is {gecikme_gunu} days past due. Thank you for your prompt attention. - VezneCepte',
    );
    _campaignTemplateCtrl = TextEditingController(
      text: isTr
          ? 'Sayın {ad}, mağazamızda tüm elektronik ve ofis ürünlerinde bu haftaya özel %15 indirim fırsatı başlamıştır! Ret: İYS - VezneCepte'
          : 'Dear {ad}, enjoy an exclusive 15% discount across electronics and office supplies this week! Opt-out: IYS - VezneCepte',
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _overdueTemplateCtrl.dispose();
    _campaignTemplateCtrl.dispose();
    super.dispose();
  }

  void _insertToken(TextEditingController ctrl, String token) {
    HapticFeedback.selectionClick();
    final text = ctrl.text;
    final sel = ctrl.selection;
    final pos = sel.isValid ? sel.start : text.length;
    final updated = text.replaceRange(pos, pos, token);
    ctrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: pos + token.length),
    );
    setState(() {});
  }

  Future<void> _dispatchBulkApi({
    required List<ContactModel> targets,
    required String template,
    required String campaignType,
    required bool kvkkChecked,
  }) async {
    final s = ref.read(stringsProvider);
    final lang = ref.read(appSettingsProvider).language;

    if (!kvkkChecked) {
      AppSnackBar.showError(
        context,
        s.trEn(
          'Lütfen KVKK / İYS ticari ileti uyumluluk onay kutusunu işaretleyin.',
          'Please confirm KVKK / commercial messaging compliance first.',
        ),
      );
      return;
    }
    if (targets.isEmpty) {
      AppSnackBar.showError(
        context,
        s.trEn('En az bir alıcı seçmelisiniz.', 'Select at least one recipient.'),
      );
      return;
    }

    setState(() => _sending = true);
    final sentCount = await SmsService.dispatchCommercialBulkSms(
      recipients: targets,
      template: template,
      campaignType: campaignType,
      lang: lang,
      repository: ref.read(erpRepositoryProvider),
    );
    if (!mounted) return;
    setState(() => _sending = false);

    AppSnackBar.showSuccess(
      context,
      s.trEn(
        '$sentCount alıcı için kişiselleştirilmiş SMS metinleri hazırlandı ve arşive kaydedildi!',
        'Personalized SMS templates prepared and logged for $sentCount recipients!',
      ),
    );
  }

  Future<void> _dispatchSingleDeviceSms({
    required ContactModel target,
    required String template,
    required String campaignType,
    required bool kvkkChecked,
  }) async {
    final s = ref.read(stringsProvider);
    final lang = ref.read(appSettingsProvider).language;
    if (!kvkkChecked) {
      AppSnackBar.showError(
        context,
        s.trEn('Lütfen KVKK / İYS onay kutusunu işaretleyin.', 'Confirm KVKK.'),
      );
      return;
    }

    final rendered = SmsService.renderTemplate(
      template: template,
      contact: target,
      lang: lang,
    );
    await SmsService.launchDeviceSms(
      contact: target,
      message: rendered,
      campaignType: campaignType,
      repository: ref.read(erpRepositoryProvider),
    );
    if (!mounted) return;
    AppSnackBar.showSuccess(
      context,
      s.trEn(
        '${target.name} için cihaz SMS ekranı açıldı ve loglandı.',
        'Device SMS composer opened and logged for ${target.name}.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(appSettingsProvider).language;
    final contactsAsync = ref.watch(allContactsProvider);
    final logsAsync = ref.watch(smsLogsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.modSms),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: s.trEn('Vadesi Geçenler', 'Overdue')),
            Tab(text: s.trEn('Toplu Kampanya', 'Bulk Campaign')),
            Tab(text: s.trEn('SMS Logları', 'SMS Logs')),
          ],
        ),
      ),
      body: contactsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Hata: $e')),
        data: (allContacts) {
          final customers = allContacts
              .where((c) => c.isCustomer && !c.isWalkIn)
              .toList();

          final overdueCustomers = customers
              .where((c) => c.overdueDays() >= _minOverdueDays)
              .toList()
            ..sort((a, b) => b.overdueDays().compareTo(a.overdueDays()));

          // Auto-populate overdue selections on first build if empty
          if (_selectedOverdueIds.isEmpty && overdueCustomers.isNotEmpty) {
            for (final c in overdueCustomers) {
              if (c.id != null) _selectedOverdueIds.add(c.id!);
            }
          }
          if (_selectedCampaignIds.isEmpty && customers.isNotEmpty) {
            for (final c in customers) {
              if (c.id != null && c.kvkkConsent) {
                _selectedCampaignIds.add(c.id!);
              }
            }
          }

          final selectedOverdueList = overdueCustomers
              .where((c) => _selectedOverdueIds.contains(c.id))
              .toList();
          final previewOverdueContact = selectedOverdueList.isNotEmpty
              ? selectedOverdueList.first
              : (overdueCustomers.isNotEmpty ? overdueCustomers.first : null);

          final selectedCampaignList = customers
              .where((c) => _selectedCampaignIds.contains(c.id))
              .toList();
          final previewCampaignContact = selectedCampaignList.isNotEmpty
              ? selectedCampaignList.first
              : (customers.isNotEmpty ? customers.first : null);

          return TabBarView(
            controller: _tabController,
            children: [
              // ---------------------------------------------------------------
              // TAB 1: OVERDUE RECEIVABLES SMS AUTOMATION
              // ---------------------------------------------------------------
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    s.trEn(
                      'Gecikme Süresi Filtresi',
                      'Overdue Days Threshold',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [1, 7, 15, 30].map((d) {
                      return ChoiceChip(
                        label: Text(s.trEn('$d+ Gün', '$d+ Days')),
                        selected: _minOverdueDays == d,
                        onSelected: (_) {
                          setState(() {
                            _minOverdueDays = d;
                            _selectedOverdueIds
                              ..clear()
                              ..addAll(
                                customers
                                    .where((c) => c.overdueDays() >= d)
                                    .map((c) => c.id!),
                              );
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // Template Editor + Variable Chips
                  _TemplateComposerCard(
                    title: s.trEn(
                      'Dinamik Hatırlatma Şablonu',
                      'Dynamic Reminder Template',
                    ),
                    controller: _overdueTemplateCtrl,
                    onChanged: () => setState(() {}),
                    tokens: const ['{ad}', '{bakiye}', '{gecikme_gunu}'],
                    onInsertToken: (t) =>
                        _insertToken(_overdueTemplateCtrl, t),
                    previewText: previewOverdueContact != null
                        ? SmsService.renderTemplate(
                            template: _overdueTemplateCtrl.text,
                            contact: previewOverdueContact,
                            lang: lang,
                          )
                        : s.trEn(
                            'Önizleme için listede vadesi geçmiş müşteri bulunmalıdır.',
                            'Select an overdue customer to preview.',
                          ),
                    strings: s,
                  ),
                  const SizedBox(height: 10),

                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _overdueKvkkConfirmed,
                    onChanged: (v) =>
                        setState(() => _overdueKvkkConfirmed = v ?? false),
                    title: Text(
                      s.trEn(
                        'KVKK & Ticari Borç Bilgilendirme Uyumluluğunu Onaylıyorum',
                        'I confirm KVKK & Commercial Notification Compliance',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _sending || selectedOverdueList.isEmpty
                              ? null
                              : () => _dispatchBulkApi(
                                    targets: selectedOverdueList,
                                    template: _overdueTemplateCtrl.text,
                                    campaignType: 'overdue',
                                    kvkkChecked: _overdueKvkkConfirmed,
                                  ),
                          icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                          label: Text(
                            s.trEn(
                              'Toplu Şablon Hazırla & Arşivle (${selectedOverdueList.length})',
                              'Batch Prepare & Log (${selectedOverdueList.length})',
                            ),
                          ),
                        ),
                      ),
                      if (previewOverdueContact != null) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _dispatchSingleDeviceSms(
                            target: previewOverdueContact,
                            template: _overdueTemplateCtrl.text,
                            campaignType: 'overdue',
                            kvkkChecked: _overdueKvkkConfirmed,
                          ),
                          icon: const Icon(Icons.sms_outlined, size: 17),
                          label: Text(s.trEn('Cihaz SMS', 'Device SMS')),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),

                  Text(
                    s.trEn(
                      'Vadesi $_minOverdueDays+ Gün Geçmiş Müşteriler (${overdueCustomers.length})',
                      'Customers $_minOverdueDays+ Days Overdue (${overdueCustomers.length})',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (overdueCustomers.isEmpty)
                    EmptyStateView(
                      icon: Icons.verified_outlined,
                      title: s.trEn(
                        'Bu Eşikte Gecikmiş Alacak Yok',
                        'No Overdue Accounts at This Threshold',
                      ),
                      subtitle: s.trEn(
                        'Daha düşük bir gün filtresi (örn. 1+ Gün) seçebilirsiniz.',
                        'Try selecting a lower day threshold such as 1+ Days.',
                      ),
                    )
                  else
                    for (final c in overdueCustomers)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: CheckboxListTile(
                          value: _selectedOverdueIds.contains(c.id),
                          onChanged: (checked) {
                            setState(() {
                              if (checked == true) {
                                _selectedOverdueIds.add(c.id!);
                              } else {
                                _selectedOverdueIds.remove(c.id);
                              }
                            });
                          },
                          title: Text(
                            c.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.8,
                            ),
                          ),
                          subtitle: Text(
                            '${c.phone} • ${AppFormatters.currency(c.balance, lang)} • '
                            '${c.overdueDays()} ${s.trEn("gün gecikme", "days overdue")}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.rose,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          secondary: IconButton(
                            tooltip: s.trEn('Cihazdan SMS At', 'Device SMS'),
                            onPressed: () => _dispatchSingleDeviceSms(
                              target: c,
                              template: _overdueTemplateCtrl.text,
                              campaignType: 'overdue',
                              kvkkChecked: _overdueKvkkConfirmed,
                            ),
                            icon: const Icon(
                              Icons.send_to_mobile_rounded,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                ],
              ),

              // ---------------------------------------------------------------
              // TAB 2: BULK CAMPAIGN SMS
              // ---------------------------------------------------------------
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _TemplateComposerCard(
                    title: s.trEn(
                      'Toplu Kampanya Mesajı',
                      'Bulk Campaign Message',
                    ),
                    controller: _campaignTemplateCtrl,
                    onChanged: () => setState(() {}),
                    tokens: const ['{ad}', '{bakiye}'],
                    onInsertToken: (t) =>
                        _insertToken(_campaignTemplateCtrl, t),
                    previewText: previewCampaignContact != null
                        ? SmsService.renderTemplate(
                            template: _campaignTemplateCtrl.text,
                            contact: previewCampaignContact,
                            lang: lang,
                          )
                        : '-',
                    strings: s,
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _campaignKvkkConfirmed,
                    onChanged: (v) =>
                        setState(() => _campaignKvkkConfirmed = v ?? false),
                    title: Text(
                      s.trEn(
                        'İYS (İleti Yönetim Sistemi) & KVKK Onaylı Alıcılara Gönderimi Onaylıyorum',
                        'I confirm IYS & KVKK Opt-In Commercial Messaging Compliance',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _sending || selectedCampaignList.isEmpty
                        ? null
                        : () => _dispatchBulkApi(
                              targets: selectedCampaignList,
                              template: _campaignTemplateCtrl.text,
                              campaignType: 'bulk',
                              kvkkChecked: _campaignKvkkConfirmed,
                            ),
                    icon: const Icon(Icons.campaign_rounded),
                    label: Text(
                      s.trEn(
                        'Kampanya Mesajlarını Hazırla & Arşivle (${selectedCampaignList.length} Kişi)',
                        'Batch Prepare & Log Campaign (${selectedCampaignList.length} Recipients)',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.trEn('Hedef Müşteriler', 'Target Customers'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (_selectedCampaignIds.length ==
                                customers.length) {
                              _selectedCampaignIds.clear();
                            } else {
                              _selectedCampaignIds
                                ..clear()
                                ..addAll(customers.map((c) => c.id!));
                            }
                          });
                        },
                        child: Text(
                          _selectedCampaignIds.length == customers.length
                              ? s.trEn('Seçimi Kaldır', 'Deselect All')
                              : s.trEn('Tümünü Seç', 'Select All'),
                        ),
                      ),
                    ],
                  ),
                  for (final c in customers)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: CheckboxListTile(
                        value: _selectedCampaignIds.contains(c.id),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selectedCampaignIds.add(c.id!);
                            } else {
                              _selectedCampaignIds.remove(c.id);
                            }
                          });
                        },
                        title: Text(
                          c.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.8,
                          ),
                        ),
                        subtitle: Text(
                          '${c.phone} • ${c.kvkkConsent ? "KVKK/İYS Onaylı" : "Onaysız"}',
                          style: const TextStyle(fontSize: 11.8),
                        ),
                      ),
                    ),
                ],
              ),

              // ---------------------------------------------------------------
              // TAB 3: SENT SMS LOG HISTORY
              // ---------------------------------------------------------------
              logsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Hata: $e')),
                data: (logs) => logs.isEmpty
                    ? EmptyStateView(
                        icon: Icons.mark_chat_read_outlined,
                        title: s.trEn('SMS Kaydı Yok', 'No SMS Logs Yet'),
                        subtitle: s.trEn(
                          'Gönderilen tüm vade hatırlatma ve kampanya mesajları burada arşivlenir.',
                          'Sent overdue reminders and bulk campaigns appear here.',
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: logs.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final log = logs[idx];
                          final isOverdue = log.campaignType == 'overdue';
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      StatusPill(
                                        label: isOverdue
                                            ? s.trEn(
                                                'Vade Hatırlatma',
                                                'Overdue',
                                              )
                                            : s.trEn('Kampanya', 'Campaign'),
                                        color: isOverdue
                                            ? AppColors.rose
                                            : AppColors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      StatusPill(
                                        label: log.channel == 'device_sms'
                                            ? s.trEn('Cihaz SMS', 'Device SMS')
                                            : s.trEn('Toplu Arşiv', 'Batch Log'),
                                        color: AppColors.emerald,
                                      ),
                                      const Spacer(),
                                      Text(
                                        AppFormatters.dateTime(
                                          log.createdAt,
                                          lang,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.lightSubtext,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${log.recipientName} (${log.phone})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    log.messageBody,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TemplateComposerCard extends StatelessWidget {
  final String title;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final List<String> tokens;
  final ValueChanged<String> onInsertToken;
  final String previewText;
  final dynamic strings;

  const _TemplateComposerCard({
    required this.title,
    required this.controller,
    required this.onChanged,
    required this.tokens,
    required this.onInsertToken,
    required this.previewText,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: tokens
                  .map(
                    (tk) => ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(
                        Icons.add_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      label: Text(
                        tk,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => onInsertToken(tk),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              maxLines: 3,
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                labelText: strings.trEn('SMS Metni', 'SMS Body') as String,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBg : AppColors.lightBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.emerald.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.trEn(
                      'CANLI MESAJ ÖNİZLEMESİ',
                      'LIVE MESSAGE PREVIEW',
                    ) as String,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.emerald,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    previewText,
                    style: const TextStyle(fontSize: 12.5, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

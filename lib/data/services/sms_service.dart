import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/utils/formatters.dart';
import '../models/contact_model.dart';
import '../models/sms_log_model.dart';
import '../repositories/erp_repository.dart';

class SmsService {
  SmsService._();

  static String renderTemplate({
    required String template,
    required ContactModel contact,
    required AppLanguage lang,
  }) {
    final balanceFormatted = AppFormatters.currency(
      contact.balance.abs(),
      lang,
    );
    final overdue = contact.overdueDays().toString();

    return template
        .replaceAll('{ad}', contact.name)
        .replaceAll('{name}', contact.name)
        .replaceAll('{bakiye}', balanceFormatted)
        .replaceAll('{balance}', balanceFormatted)
        .replaceAll('{gecikme_gunu}', overdue)
        .replaceAll('{overdue_days}', overdue);
  }

  /// Launches the native iOS/Android SMS composer via `sms:` URI scheme and logs the dispatch.
  static Future<bool> launchDeviceSms({
    required ContactModel contact,
    required String message,
    required String campaignType,
    required ErpRepository repository,
  }) async {
    final cleanPhone = contact.phone.replaceAll(' ', '');
    final uri = Uri(
      scheme: 'sms',
      path: cleanPhone,
      queryParameters: <String, String>{'body': message},
    );

    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    await repository.logSentSmsBatch([
      SmsLogModel(
        contactId: contact.id,
        recipientName: contact.name,
        phone: contact.phone,
        campaignType: campaignType,
        channel: 'device_sms',
        messageBody: message,
        status: launched ? 'sent' : 'queued',
        createdAt: DateTime.now(),
      ),
    ]);

    return launched;
  }

  /// Simulates commercial Bulk SMS API gateway (NetGSM / İleti Merkezi) with IYS compliance logging.
  static Future<int> dispatchCommercialBulkSms({
    required List<ContactModel> recipients,
    required String template,
    required String campaignType,
    required AppLanguage lang,
    required ErpRepository repository,
  }) async {
    if (recipients.isEmpty) return 0;

    // Realistic commercial REST API batch handshake latency
    await Future<void>.delayed(const Duration(milliseconds: 450));

    final now = DateTime.now();
    final logs = <SmsLogModel>[];
    for (final c in recipients) {
      final body = renderTemplate(
        template: template,
        contact: c,
        lang: lang,
      );
      logs.add(
        SmsLogModel(
          contactId: c.id,
          recipientName: c.name,
          phone: c.phone.isEmpty ? '-' : c.phone,
          campaignType: campaignType,
          channel: 'api_netgsm',
          messageBody: body,
          status: 'delivered',
          createdAt: now,
        ),
      );
    }

    await repository.logSentSmsBatch(logs);
    return logs.length;
  }
}

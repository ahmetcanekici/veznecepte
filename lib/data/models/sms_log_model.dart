class SmsLogModel {
  final int? id;
  final int? contactId;
  final String recipientName;
  final String phone;
  final String campaignType; // 'overdue' | 'bulk'
  final String channel; // 'device_sms' | 'api_netgsm'
  final String messageBody;
  final String status; // 'sent' | 'delivered' | 'queued'
  final DateTime createdAt;

  const SmsLogModel({
    this.id,
    this.contactId,
    required this.recipientName,
    required this.phone,
    required this.campaignType,
    required this.channel,
    required this.messageBody,
    this.status = 'delivered',
    required this.createdAt,
  });

  factory SmsLogModel.fromMap(Map<String, Object?> map) {
    return SmsLogModel(
      id: map['id'] as int?,
      contactId: map['contact_id'] as int?,
      recipientName: (map['recipient_name'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      campaignType: (map['campaign_type'] as String?) ?? 'overdue',
      channel: (map['channel'] as String?) ?? 'api_netgsm',
      messageBody: (map['message_body'] as String?) ?? '',
      status: (map['status'] as String?) ?? 'delivered',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'contact_id': contactId,
      'recipient_name': recipientName,
      'phone': phone,
      'campaign_type': campaignType,
      'channel': channel,
      'message_body': messageBody,
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

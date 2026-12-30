class CheckNoteModel {
  final int? id;
  final String type; // 'received' (Alınan) | 'issued' (Verilen)
  final String documentKind; // 'check' (Çek) | 'promissory' (Senet)
  final String checkNo;
  final String bankName;
  final int contactId;
  final String? contactName;
  final int? settledAccountId;
  final String? settledAccountName;
  final double amount;
  final DateTime issueDate;
  final DateTime dueDate;
  final String status;
  // 'portfolio' (Portföyde), 'in_collection' (Tahsilde), 'paid' (Ödendi), 'endorsed' (Ciro Edildi), 'bounced' (Karşılıksız)
  final String notes;
  final DateTime createdAt;

  const CheckNoteModel({
    this.id,
    required this.type,
    this.documentKind = 'check',
    required this.checkNo,
    required this.bankName,
    required this.contactId,
    this.contactName,
    this.settledAccountId,
    this.settledAccountName,
    required this.amount,
    required this.issueDate,
    required this.dueDate,
    required this.status,
    this.notes = '',
    required this.createdAt,
  });

  bool get isReceived => type == 'received';
  bool get isPaid => status == 'paid';

  int daysUntilDue([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return due.difference(today).inDays;
  }

  factory CheckNoteModel.fromMap(Map<String, Object?> map) {
    return CheckNoteModel(
      id: map['id'] as int?,
      type: (map['type'] as String?) ?? 'received',
      documentKind: (map['document_kind'] as String?) ?? 'check',
      checkNo: (map['check_no'] as String?) ?? '',
      bankName: (map['bank_name'] as String?) ?? '',
      contactId: (map['contact_id'] as num).toInt(),
      contactName: map['contact_name'] as String?,
      settledAccountId: map['settled_account_id'] as int?,
      settledAccountName: map['settled_account_name'] as String?,
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      issueDate: DateTime.tryParse((map['issue_date'] as String?) ?? '') ??
          DateTime.now(),
      dueDate: DateTime.tryParse((map['due_date'] as String?) ?? '') ??
          DateTime.now(),
      status: (map['status'] as String?) ?? 'portfolio',
      notes: (map['notes'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'type': type,
      'document_kind': documentKind,
      'check_no': checkNo,
      'bank_name': bankName,
      'contact_id': contactId,
      'settled_account_id': settledAccountId,
      'amount': amount,
      'issue_date': issueDate.toIso8601String(),
      'due_date': dueDate.toIso8601String(),
      'status': status,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

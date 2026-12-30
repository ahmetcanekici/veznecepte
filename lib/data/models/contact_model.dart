class ContactModel {
  final int? id;
  final String type; // 'customer', 'supplier', 'both'
  final String name;
  final String phone;
  final String email;
  final String taxNo;
  final String address;
  final int paymentTermDays;
  final double balance; // > 0: customer owes us (Alacak), < 0: we owe (Borç)
  final DateTime? oldestUnpaidDueDate;
  final bool kvkkConsent;
  final bool isWalkIn;
  final DateTime createdAt;

  const ContactModel({
    this.id,
    required this.type,
    required this.name,
    required this.phone,
    this.email = '',
    this.taxNo = '',
    this.address = '',
    this.paymentTermDays = 15,
    this.balance = 0.0,
    this.oldestUnpaidDueDate,
    this.kvkkConsent = true,
    this.isWalkIn = false,
    required this.createdAt,
  });

  bool get isCustomer => type == 'customer' || type == 'both';
  bool get isSupplier => type == 'supplier' || type == 'both';
  bool get hasReceivable => balance > 0.01;
  bool get hasPayable => balance < -0.01;

  int overdueDays([DateTime? reference]) {
    if (!hasReceivable || oldestUnpaidDueDate == null) return 0;
    final now = reference ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(
      oldestUnpaidDueDate!.year,
      oldestUnpaidDueDate!.month,
      oldestUnpaidDueDate!.day,
    );
    final diff = today.difference(due).inDays;
    return diff > 0 ? diff : 0;
  }

  bool get isOverdue => overdueDays() > 0;

  factory ContactModel.fromMap(Map<String, Object?> map) {
    final dueRaw = map['oldest_unpaid_due_date'] as String?;
    return ContactModel(
      id: map['id'] as int?,
      type: (map['type'] as String?) ?? 'customer',
      name: (map['name'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      taxNo: (map['tax_no'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      paymentTermDays: ((map['payment_term_days'] as num?) ?? 15).toInt(),
      balance: ((map['balance'] as num?) ?? 0).toDouble(),
      oldestUnpaidDueDate:
          (dueRaw != null && dueRaw.isNotEmpty) ? DateTime.tryParse(dueRaw) : null,
      kvkkConsent: ((map['kvkk_consent'] as int?) ?? 1) == 1,
      isWalkIn: ((map['is_walk_in'] as int?) ?? 0) == 1,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'type': type,
      'name': name,
      'phone': phone,
      'email': email,
      'tax_no': taxNo,
      'address': address,
      'payment_term_days': paymentTermDays,
      'balance': balance,
      'oldest_unpaid_due_date': oldestUnpaidDueDate?.toIso8601String(),
      'kvkk_consent': kvkkConsent ? 1 : 0,
      'is_walk_in': isWalkIn ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  ContactModel copyWith({
    int? id,
    String? type,
    String? name,
    String? phone,
    String? email,
    String? taxNo,
    String? address,
    int? paymentTermDays,
    double? balance,
    DateTime? oldestUnpaidDueDate,
    bool clearDueDate = false,
    bool? kvkkConsent,
    bool? isWalkIn,
    DateTime? createdAt,
  }) {
    return ContactModel(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      taxNo: taxNo ?? this.taxNo,
      address: address ?? this.address,
      paymentTermDays: paymentTermDays ?? this.paymentTermDays,
      balance: balance ?? this.balance,
      oldestUnpaidDueDate: clearDueDate
          ? null
          : (oldestUnpaidDueDate ?? this.oldestUnpaidDueDate),
      kvkkConsent: kvkkConsent ?? this.kvkkConsent,
      isWalkIn: isWalkIn ?? this.isWalkIn,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class ContactTransactionModel {
  final int? id;
  final int contactId;
  final int? invoiceId;
  final int? accountId;
  final String? accountName;
  final String type; // 'debit', 'credit', 'collection', 'payment'
  final double amount;
  final double balanceAfter;
  final DateTime? dueDate;
  final String description;
  final DateTime createdAt;

  const ContactTransactionModel({
    this.id,
    required this.contactId,
    this.invoiceId,
    this.accountId,
    this.accountName,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    this.dueDate,
    required this.description,
    required this.createdAt,
  });

  factory ContactTransactionModel.fromMap(Map<String, Object?> map) {
    final dueRaw = map['due_date'] as String?;
    return ContactTransactionModel(
      id: map['id'] as int?,
      contactId: (map['contact_id'] as num).toInt(),
      invoiceId: map['invoice_id'] as int?,
      accountId: map['account_id'] as int?,
      accountName: map['account_name'] as String?,
      type: (map['type'] as String?) ?? 'debit',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      balanceAfter: ((map['balance_after'] as num?) ?? 0).toDouble(),
      dueDate:
          (dueRaw != null && dueRaw.isNotEmpty) ? DateTime.tryParse(dueRaw) : null,
      description: (map['description'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'contact_id': contactId,
      'invoice_id': invoiceId,
      'account_id': accountId,
      'type': type,
      'amount': amount,
      'balance_after': balanceAfter,
      'due_date': dueDate?.toIso8601String(),
      'description': description,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

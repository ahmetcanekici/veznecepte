class AccountModel {
  final int? id;
  final String type; // 'cash' | 'bank'
  final String name;
  final String bankName;
  final String iban;
  final String currency;
  final double balance;
  final bool isDefault;
  final DateTime createdAt;

  const AccountModel({
    this.id,
    required this.type,
    required this.name,
    this.bankName = '',
    this.iban = '',
    this.currency = 'TRY',
    this.balance = 0.0,
    this.isDefault = false,
    required this.createdAt,
  });

  bool get isCash => type == 'cash';
  bool get isBank => type == 'bank';

  factory AccountModel.fromMap(Map<String, Object?> map) {
    return AccountModel(
      id: map['id'] as int?,
      type: (map['type'] as String?) ?? 'cash',
      name: (map['name'] as String?) ?? '',
      bankName: (map['bank_name'] as String?) ?? '',
      iban: (map['iban'] as String?) ?? '',
      currency: (map['currency'] as String?) ?? 'TRY',
      balance: ((map['balance'] as num?) ?? 0).toDouble(),
      isDefault: ((map['is_default'] as int?) ?? 0) == 1,
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'type': type,
      'name': name,
      'bank_name': bankName,
      'iban': iban,
      'currency': currency,
      'balance': balance,
      'is_default': isDefault ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  AccountModel copyWith({
    int? id,
    String? type,
    String? name,
    String? bankName,
    String? iban,
    String? currency,
    double? balance,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return AccountModel(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      bankName: bankName ?? this.bankName,
      iban: iban ?? this.iban,
      currency: currency ?? this.currency,
      balance: balance ?? this.balance,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class AccountTransactionModel {
  final int? id;
  final int accountId;
  final String? accountName;
  final int? relatedAccountId;
  final String? relatedAccountName;
  final int? invoiceId;
  final int? contactId;
  final String? contactName;
  final String type;
  // 'income', 'expense', 'transfer_in', 'transfer_out', 'sale', 'purchase', 'collection', 'payment', 'check_settlement'
  final String direction; // 'in' | 'out'
  final String category;
  final double amount;
  final String description;
  final DateTime createdAt;

  const AccountTransactionModel({
    this.id,
    required this.accountId,
    this.accountName,
    this.relatedAccountId,
    this.relatedAccountName,
    this.invoiceId,
    this.contactId,
    this.contactName,
    required this.type,
    required this.direction,
    required this.category,
    required this.amount,
    required this.description,
    required this.createdAt,
  });

  bool get isInflow => direction == 'in';

  factory AccountTransactionModel.fromMap(Map<String, Object?> map) {
    return AccountTransactionModel(
      id: map['id'] as int?,
      accountId: (map['account_id'] as num).toInt(),
      accountName: map['account_name'] as String?,
      relatedAccountId: map['related_account_id'] as int?,
      relatedAccountName: map['related_account_name'] as String?,
      invoiceId: map['invoice_id'] as int?,
      contactId: map['contact_id'] as int?,
      contactName: map['contact_name'] as String?,
      type: (map['type'] as String?) ?? 'income',
      direction: (map['direction'] as String?) ?? 'in',
      category: (map['category'] as String?) ?? 'Genel',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      description: (map['description'] as String?) ?? '',
      createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'account_id': accountId,
      'related_account_id': relatedAccountId,
      'invoice_id': invoiceId,
      'contact_id': contactId,
      'type': type,
      'direction': direction,
      'category': category,
      'amount': amount,
      'description': description,
      'created_at': createdAt.toIso8601String(),
    };
  }
}

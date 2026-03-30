class Transaction {
  final String id;
  final String userId;
  final String customerId;
  final double amount;
  final String type; // 'advance' or 'debt'
  final String? note;
  final String? invoiceUrl;
  final DateTime date;
  final DateTime createdAt;
  final bool isSynced;

  // Joined field (not stored)
  final String? customerName;

  Transaction({
    required this.id,
    required this.userId,
    required this.customerId,
    required this.amount,
    required this.type,
    this.note,
    this.invoiceUrl,
    required this.date,
    required this.createdAt,
    this.isSynced = true,
    this.customerName,
  });

  bool get isAdvance => type == 'advance';
  bool get isDebt => type == 'debt';

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      customerId: json['customer_id'] as String,
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toDouble()
          : double.parse(json['amount'].toString()),
      type: json['type'] as String,
      note: json['note'] as String?,
      invoiceUrl: json['invoice_url'] as String?,
      date: DateTime.parse(json['date'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      isSynced: json['is_synced'] as bool? ?? true,
      customerName: json['customer_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'customer_id': customerId,
      'amount': amount,
      'type': type,
      'note': note,
      'invoice_url': invoiceUrl,
      'date': date.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toLocalJson() {
    return {
      ...toJson(),
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory Transaction.fromLocalJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      customerId: json['customer_id'] as String,
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toDouble()
          : double.parse(json['amount'].toString()),
      type: json['type'] as String,
      note: json['note'] as String?,
      invoiceUrl: json['invoice_url'] as String?,
      date: DateTime.parse(json['date'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      isSynced: (json['is_synced'] as int?) == 1,
      customerName: json['customer_name'] as String?,
    );
  }

  Transaction copyWith({
    String? id,
    String? userId,
    String? customerId,
    double? amount,
    String? type,
    String? note,
    String? invoiceUrl,
    DateTime? date,
    DateTime? createdAt,
    bool? isSynced,
    String? customerName,
  }) {
    return Transaction(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      customerId: customerId ?? this.customerId,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      note: note ?? this.note,
      invoiceUrl: invoiceUrl ?? this.invoiceUrl,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      isSynced: isSynced ?? this.isSynced,
      customerName: customerName ?? this.customerName,
    );
  }
}

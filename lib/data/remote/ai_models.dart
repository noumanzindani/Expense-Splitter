import '../../domain/split.dart';

/// Typed views over the AI gateway's JSON responses. Amounts arrive as decimal
/// strings (e.g. "42.50"); the UI converts them to minor units with the
/// currency-aware `Money` helper, so precision stays in one place.

class ReceiptLineItem {
  const ReceiptLineItem({required this.description, required this.amount});

  final String description;
  final String amount; // decimal string

  factory ReceiptLineItem.fromJson(Map<String, dynamic> json) {
    return ReceiptLineItem(
      description: (json['description'] ?? '').toString(),
      amount: (json['amount'] ?? '').toString(),
    );
  }
}

class ReceiptScan {
  const ReceiptScan({
    required this.merchant,
    required this.purchasedAt,
    required this.currency,
    required this.total,
    required this.category,
    required this.lineItems,
  });

  final String? merchant;
  final DateTime? purchasedAt;
  final String? currency;
  final String? total; // decimal string
  final String category;
  final List<ReceiptLineItem> lineItems;

  factory ReceiptScan.fromJson(Map<String, dynamic> json) {
    return ReceiptScan(
      merchant: json['merchant'] as String?,
      purchasedAt: _parseDate(json['purchased_at']),
      currency: json['currency'] as String?,
      total: json['total']?.toString(),
      category: (json['category'] ?? 'Other').toString(),
      lineItems: ((json['line_items'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ReceiptLineItem.fromJson)
          .toList(),
    );
  }
}

class ParsedExpense {
  const ParsedExpense({
    required this.description,
    required this.total,
    required this.currency,
    required this.paidBy,
    required this.participants,
    required this.splitType,
    required this.category,
    required this.date,
  });

  final String description;
  final String? total; // decimal string
  final String currency;
  final String? paidBy; // member name, or null if unclear/self
  final List<String> participants; // member names
  final SplitType splitType;
  final String category;
  final DateTime? date;

  factory ParsedExpense.fromJson(Map<String, dynamic> json) {
    return ParsedExpense(
      description: (json['description'] ?? '').toString(),
      total: json['total']?.toString(),
      currency: (json['currency'] ?? 'USD').toString(),
      paidBy: json['paid_by'] as String?,
      participants: ((json['participants'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      splitType: _parseSplitType(json['split_type']),
      category: (json['category'] ?? 'Other').toString(),
      date: _parseDate(json['date']),
    );
  }
}

class SpendingInsights {
  const SpendingInsights({required this.summary, required this.tips});

  final String summary;
  final List<String> tips;

  factory SpendingInsights.fromJson(Map<String, dynamic> json) {
    return SpendingInsights(
      summary: (json['summary'] ?? '').toString(),
      tips: ((json['tips'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

DateTime? _parseDate(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

SplitType _parseSplitType(Object? raw) {
  return switch (raw) {
    'exact' => SplitType.exact,
    'percentage' => SplitType.percentage,
    'shares' => SplitType.shares,
    _ => SplitType.equal,
  };
}

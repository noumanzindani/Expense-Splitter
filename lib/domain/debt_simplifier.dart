/// A suggested payment: [fromId] (a debtor) should pay [toId] (a creditor)
/// [amountMinor] minor units to move both toward settled.
class SettlementSuggestion {
  const SettlementSuggestion({
    required this.fromId,
    required this.toId,
    required this.amountMinor,
  });

  final String fromId;
  final String toId;
  final int amountMinor;

  @override
  bool operator ==(Object other) =>
      other is SettlementSuggestion &&
      other.fromId == fromId &&
      other.toId == toId &&
      other.amountMinor == amountMinor;

  @override
  int get hashCode => Object.hash(fromId, toId, amountMinor);

  @override
  String toString() =>
      'SettlementSuggestion($fromId -> $toId: $amountMinor)';
}

/// Reduces a set of net balances (as produced by `computeNetBalances`) into the
/// fewest transfers that settle everyone up, using the greedy minimum-cash-flow
/// method: repeatedly match the largest creditor with the largest debtor and
/// transfer the smaller of the two amounts. Produces at most n-1 transfers.
///
/// Ties are broken by member id (ascending) so the result is deterministic.
List<SettlementSuggestion> simplifyDebts(Map<String, int> netBalances) {
  final net = <String, int>{
    for (final e in netBalances.entries)
      if (e.value != 0) e.key: e.value,
  };

  final suggestions = <SettlementSuggestion>[];

  while (net.isNotEmpty) {
    final creditor = _extreme(net, findMax: true); // largest positive
    final debtor = _extreme(net, findMax: false); // most negative
    if (creditor == null || debtor == null) break;

    final amount =
        net[creditor]! < -net[debtor]! ? net[creditor]! : -net[debtor]!;
    suggestions.add(SettlementSuggestion(
      fromId: debtor,
      toId: creditor,
      amountMinor: amount,
    ));

    net[creditor] = net[creditor]! - amount;
    net[debtor] = net[debtor]! + amount;
    if (net[creditor] == 0) net.remove(creditor);
    if (net[debtor] == 0) net.remove(debtor);
  }

  return suggestions;
}

/// Returns the id with the max (or min) balance, tie-broken by id ascending.
/// Only considers strictly positive balances when [findMax], strictly negative
/// otherwise, so it returns null when no creditor / debtor remains.
String? _extreme(Map<String, int> net, {required bool findMax}) {
  String? best;
  for (final entry in net.entries) {
    final qualifies = findMax ? entry.value > 0 : entry.value < 0;
    if (!qualifies) continue;
    if (best == null) {
      best = entry.key;
      continue;
    }
    final current = net[best]!;
    final isBetter =
        findMax ? entry.value > current : entry.value < current;
    final isTie = entry.value == current;
    if (isBetter || (isTie && entry.key.compareTo(best) < 0)) {
      best = entry.key;
    }
  }
  return best;
}

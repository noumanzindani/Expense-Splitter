/// Computes each member's net balance in minor units.
///
/// A positive net means the member is **owed** money (a creditor); a negative
/// net means the member **owes** money (a debtor). Given consistent inputs
/// (each expense's shares sum to its amount) the nets sum to zero.
///
/// Inputs are plain records so this stays decoupled from the database and is
/// trivially testable:
/// - [expenses]: who paid and how much.
/// - [splits]: each member's share of some expense.
/// - [settlements]: real payments from one member to another.
Map<String, int> computeNetBalances({
  required Iterable<({String payerId, int amountMinor})> expenses,
  required Iterable<({String memberId, int shareMinor})> splits,
  required Iterable<({String fromId, String toId, int amountMinor})> settlements,
}) {
  final net = <String, int>{};
  void add(String id, int delta) => net[id] = (net[id] ?? 0) + delta;

  for (final e in expenses) {
    add(e.payerId, e.amountMinor);
  }
  for (final s in splits) {
    add(s.memberId, -s.shareMinor);
  }
  for (final s in settlements) {
    // The payer settles debt (moves up toward zero); the receiver moves down.
    add(s.fromId, s.amountMinor);
    add(s.toId, -s.amountMinor);
  }
  return net;
}

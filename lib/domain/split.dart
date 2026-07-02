/// How an expense is divided among members.
enum SplitType { equal, exact, percentage, shares }

/// Splits [totalMinor] equally among [memberIds]. Any remainder cents are given
/// one-each to the earliest-listed members so the shares sum exactly to the
/// total.
Map<String, int> equalShares(int totalMinor, List<String> memberIds) {
  return _largestRemainder(
    totalMinor,
    {for (final id in memberIds) id: 1},
  );
}

/// Splits [totalMinor] in proportion to integer [weights] (e.g. 1 share vs 2
/// shares), summing exactly to the total via largest-remainder rounding.
Map<String, int> weightedShares(int totalMinor, Map<String, int> weights) {
  return _largestRemainder(totalMinor, weights);
}

/// Splits [totalMinor] by [percentages] (which should sum to ~100), summing
/// exactly to the total via largest-remainder rounding.
Map<String, int> percentageShares(
    int totalMinor, Map<String, double> percentages) {
  return _largestRemainder(totalMinor, percentages);
}

/// Whether [shares] add up exactly to [totalMinor].
bool sharesSumToTotal(int totalMinor, Iterable<int> shares) {
  return shares.fold<int>(0, (sum, s) => sum + s) == totalMinor;
}

/// Distributes [total] across the given [weights] using the largest-remainder
/// method: each member gets floor(ideal), then the leftover units go one-each to
/// the members with the largest fractional remainders (ties broken by insertion
/// order for determinism). Guarantees the result sums exactly to [total].
Map<String, int> _largestRemainder(int total, Map<String, num> weights) {
  final ids = weights.keys.toList();
  final totalWeight = weights.values.fold<num>(0, (sum, w) => sum + w);
  if (totalWeight <= 0) {
    throw ArgumentError('weights must sum to a positive value');
  }

  final result = <String, int>{};
  final fraction = <String, double>{};
  final index = <String, int>{};
  var assigned = 0;
  for (var i = 0; i < ids.length; i++) {
    final id = ids[i];
    final ideal = total * weights[id]! / totalWeight;
    final floor = ideal.floor();
    result[id] = floor;
    fraction[id] = ideal - floor;
    index[id] = i;
    assigned += floor;
  }

  var remaining = (total - assigned).clamp(0, ids.length);
  final order = List<String>.from(ids)
    ..sort((a, b) {
      final byFraction = fraction[b]!.compareTo(fraction[a]!); // desc
      if (byFraction != 0) return byFraction;
      return index[a]!.compareTo(index[b]!); // stable tie-break
    });
  for (var i = 0; i < remaining; i++) {
    result[order[i]] = result[order[i]]! + 1;
  }

  return {for (final id in ids) id: result[id]!};
}

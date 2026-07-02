import 'package:expense_splitter/data/db/database.dart';
import 'package:expense_splitter/data/repositories/providers.dart';
import 'package:expense_splitter/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Groups screen shows the empty state on first launch',
      (tester) async {
    // Smoke-test the UI shell in isolation: override the leaf stream with a
    // deterministic empty result instead of driving the real Drift DB through
    // the widget tester's fake-async clock (which never advances Drift's real
    // async I/O, leaving the loading spinner up forever).
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupsProvider.overrideWith((ref) => Stream.value(const <Group>[])),
        ],
        child: const ExpenseSplitterApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Groups'), findsOneWidget);
    expect(find.text('New group'), findsOneWidget);
    expect(
      find.text('No groups yet.\nCreate one to start splitting expenses.'),
      findsOneWidget,
    );
  });
}

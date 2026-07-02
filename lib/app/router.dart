import 'package:go_router/go_router.dart';

import '../features/expenses/add_expense_screen.dart';
import '../features/groups/create_group_screen.dart';
import '../features/groups/group_detail_screen.dart';
import '../features/groups/groups_screen.dart';
import '../features/insights/insights_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settle_up/settle_up_screen.dart';

/// App navigation. Named routes only. `/group/new` is declared before the
/// `/group/:id` pattern so "new" isn't captured as a group id.
final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      name: 'groups',
      builder: (context, state) => const GroupsScreen(),
    ),
    GoRoute(
      path: '/group/new',
      name: 'group-new',
      builder: (context, state) => const CreateGroupScreen(),
    ),
    GoRoute(
      path: '/group/:id',
      name: 'group-detail',
      builder: (context, state) =>
          GroupDetailScreen(groupId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/group/:id/add-expense',
      name: 'add-expense',
      builder: (context, state) =>
          AddExpenseScreen(groupId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/group/:id/settle',
      name: 'settle-up',
      builder: (context, state) =>
          SettleUpScreen(groupId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/group/:id/insights',
      name: 'insights',
      builder: (context, state) =>
          InsightsScreen(groupId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/settings',
      name: 'settings',
      builder: (context, state) => const SettingsScreen(),
    ),
  ],
);

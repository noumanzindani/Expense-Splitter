import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/categories.dart';
import '../../core/money.dart';
import '../../data/db/database.dart';
import '../../data/remote/ai_exceptions.dart';
import '../../data/remote/ai_models.dart';
import '../../data/repositories/ai_providers.dart';
import '../../data/repositories/providers.dart';
import '../../domain/split.dart';
import '../ai/receipt_picker.dart';
import '../premium/paywall.dart';

/// Loads the group's members, then hands off to the stateful form. Splitting it
/// this way lets the form create one text controller per member in initState.
class AddExpenseScreen extends ConsumerWidget {
  const AddExpenseScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(groupMembersProvider(groupId));
    final currency =
        ref.watch(groupProvider(groupId)).asData?.value?.currencyCode ?? 'USD';

    return members.when(
      loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Error: $e'))),
      data: (list) {
        if (list.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Add expense')),
            body: const Center(
                child: Text('Add members to the group first.')),
          );
        }
        return _AddExpenseForm(
            groupId: groupId, members: list, currency: currency);
      },
    );
  }
}

class _AddExpenseForm extends ConsumerStatefulWidget {
  const _AddExpenseForm({
    required this.groupId,
    required this.members,
    required this.currency,
  });

  final String groupId;
  final List<Member> members;
  final String currency;

  @override
  ConsumerState<_AddExpenseForm> createState() => _AddExpenseFormState();
}

class _AddExpenseFormState extends ConsumerState<_AddExpenseForm> {
  final _descController = TextEditingController();
  final _amountController = TextEditingController();
  late final Map<String, TextEditingController> _perMember = {
    for (final m in widget.members) m.id: TextEditingController(),
  };

  late String _paidById = widget.members.first.id;
  late final Set<String> _participants = {for (final m in widget.members) m.id};
  DateTime _date = DateTime.now();
  SplitType _splitType = SplitType.equal;
  String? _category;
  bool _saving = false;
  bool _aiBusy = false;

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    for (final c in _perMember.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Computes per-member shares for the current split type, or an error string.
  ({Map<String, int>? shares, String? error}) _computeShares() {
    final amount = Money.tryParseToMinor(_amountController.text, widget.currency);
    if (amount == null || amount <= 0) {
      return (shares: null, error: 'Enter a valid amount.');
    }
    switch (_splitType) {
      case SplitType.equal:
        if (_participants.isEmpty) {
          return (shares: null, error: 'Select at least one participant.');
        }
        return (shares: equalShares(amount, _participants.toList()), error: null);
      case SplitType.exact:
        final map = <String, int>{};
        var sum = 0;
        for (final m in widget.members) {
          final v = Money.tryParseToMinor(_perMember[m.id]!.text, widget.currency) ?? 0;
          if (v > 0) map[m.id] = v;
          sum += v;
        }
        if (map.isEmpty) return (shares: null, error: 'Enter amounts.');
        if (sum != amount) {
          return (
            shares: null,
            error: 'Amounts total ${Money.format(sum, widget.currency)}, '
                'need ${Money.format(amount, widget.currency)}.'
          );
        }
        return (shares: map, error: null);
      case SplitType.percentage:
        final pct = <String, double>{};
        var sum = 0.0;
        for (final m in widget.members) {
          final v = double.tryParse(_perMember[m.id]!.text.trim()) ?? 0;
          if (v > 0) pct[m.id] = v;
          sum += v;
        }
        if (pct.isEmpty) return (shares: null, error: 'Enter percentages.');
        if ((sum - 100).abs() > 0.01) {
          return (
            shares: null,
            error: 'Percentages total ${sum.toStringAsFixed(2)}%, need 100%.'
          );
        }
        return (shares: percentageShares(amount, pct), error: null);
      case SplitType.shares:
        final weights = <String, int>{};
        for (final m in widget.members) {
          final v = int.tryParse(_perMember[m.id]!.text.trim()) ?? 0;
          if (v > 0) weights[m.id] = v;
        }
        if (weights.isEmpty) return (shares: null, error: 'Enter share weights.');
        return (shares: weightedShares(amount, weights), error: null);
    }
  }

  Future<void> _save(Map<String, int> shares) async {
    setState(() => _saving = true);
    try {
      final amount =
          Money.tryParseToMinor(_amountController.text, widget.currency)!;
      await ref.read(expenseRepositoryProvider).addExpense(
            groupId: widget.groupId,
            description: _descController.text.trim(),
            amountMinor: amount,
            currencyCode: widget.currency,
            paidByMemberId: _paidById,
            category: _category,
            date: _date,
            shares: shares,
          );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not save: $e')));
      }
    }
  }

  // --- AI features -------------------------------------------------------

  /// Maps an AI-provided member name back to its id (case-insensitive).
  String? _memberIdForName(String? name) {
    if (name == null) return null;
    final target = name.toLowerCase().trim();
    for (final m in widget.members) {
      if (m.name.toLowerCase().trim() == target) return m.id;
    }
    return null;
  }

  Future<void> _smartAdd() async {
    if (!await ensurePremium(context, ref)) return;
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.bolt),
            title: const Text('Describe it'),
            subtitle: const Text('e.g. "dinner 40 split with Sam"'),
            onTap: () => Navigator.pop(context, 'describe'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long),
            title: const Text('Scan a receipt'),
            subtitle: const Text('Snap a photo to fill in the details'),
            onTap: () => Navigator.pop(context, 'scan'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (choice == 'describe') {
      await _describeExpense();
    } else if (choice == 'scan') {
      await _scanReceipt();
    }
  }

  Future<void> _describeExpense() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Describe the expense'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'dinner 40 split with Sam and Alex',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Parse'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.isEmpty) return;

    await _runAi(() async {
      final parsed = await ref.read(aiRepositoryProvider).parseExpense(
            text: text,
            members: [for (final m in widget.members) m.name],
            currency: widget.currency,
          );
      _applyParsed(parsed);
    });
  }

  Future<void> _scanReceipt() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Choose from library'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (source == null) return;

    final image = await pickAndCompressReceipt(source);
    if (image == null) return;

    await _runAi(() async {
      final scan = await ref.read(aiRepositoryProvider).scanReceipt(
            imageBytes: image.bytes,
            filename: image.filename,
            mediaType: image.mediaType,
          );
      _applyReceipt(scan);
    });
  }

  Future<void> _suggestCategory() async {
    final desc = _descController.text.trim();
    if (desc.isEmpty) {
      _showMessage('Enter a description first.');
      return;
    }
    if (!await ensurePremium(context, ref)) return;
    if (!mounted) return;

    await _runAi(() async {
      final amount = _amountController.text.trim();
      final category = await ref.read(aiRepositoryProvider).categorize(
            description: desc,
            amount: amount.isEmpty ? null : amount,
            currency: widget.currency,
          );
      if (kExpenseCategories.contains(category)) {
        setState(() => _category = category);
      }
    });
  }

  void _applyParsed(ParsedExpense p) {
    setState(() {
      if (p.description.isNotEmpty) _descController.text = p.description;
      final minor = p.total != null
          ? Money.tryParseToMinor(p.total!, widget.currency)
          : null;
      if (minor != null) {
        _amountController.text = Money.editString(minor, widget.currency);
      }
      final paidId = _memberIdForName(p.paidBy);
      if (paidId != null) _paidById = paidId;
      final ids =
          p.participants.map(_memberIdForName).whereType<String>().toSet();
      if (ids.isNotEmpty) {
        _participants
          ..clear()
          ..addAll(ids);
      }
      // The gateway returns participants for an equal split; the user can switch.
      _splitType = SplitType.equal;
      if (kExpenseCategories.contains(p.category)) _category = p.category;
      if (p.date != null) _date = p.date!;
    });
    _showMessage('Filled in from your description — review and save.');
  }

  void _applyReceipt(ReceiptScan r) {
    setState(() {
      if (r.merchant != null && r.merchant!.isNotEmpty) {
        _descController.text = r.merchant!;
      }
      final minor = r.total != null
          ? Money.tryParseToMinor(r.total!, widget.currency)
          : null;
      if (minor != null) {
        _amountController.text = Money.editString(minor, widget.currency);
      }
      if (kExpenseCategories.contains(r.category)) _category = r.category;
      if (r.purchasedAt != null) _date = r.purchasedAt!;
    });
    _showMessage('Filled in from the receipt — review and save.');
  }

  /// Runs an AI action with a busy indicator and normalized error handling.
  Future<void> _runAi(Future<void> Function() action) async {
    setState(() => _aiBusy = true);
    try {
      await action();
    } on AiException catch (e) {
      if (mounted) _showMessage(e.message);
    } catch (_) {
      if (mounted) _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final result = _computeShares();
    final shares = result.shares;
    final canSave = _descController.text.trim().isNotEmpty &&
        shares != null &&
        !_saving;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add expense'),
        actions: [
          IconButton(
            tooltip: 'Smart add',
            onPressed: _aiBusy ? null : _smartAdd,
            icon: const Icon(Icons.auto_awesome),
          ),
        ],
        bottom: _aiBusy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _descController,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountController,
            decoration: InputDecoration(
              labelText: 'Amount (${widget.currency})',
              border: const OutlineInputBorder(),
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _paidById,
            decoration: const InputDecoration(
              labelText: 'Paid by',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final m in widget.members)
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: (v) => setState(() => _paidById = v ?? _paidById),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Uncategorized')),
                    for (final c in kExpenseCategories)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _category = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Suggest category with AI',
                onPressed: _aiBusy ? null : _suggestCategory,
                icon: const Icon(Icons.auto_awesome),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: Theme.of(context).colorScheme.outline),
              borderRadius: BorderRadius.circular(4),
            ),
            leading: const Padding(
              padding: EdgeInsets.only(left: 12),
              child: Icon(Icons.event),
            ),
            title: Text(DateFormat.yMMMd().format(_date)),
            trailing: const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Text('Change'),
            ),
            onTap: _pickDate,
          ),
          const SizedBox(height: 24),
          Text('Split', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<SplitType>(
            // Drop the selected-checkmark so the labels ("Equal", "Shares") fit
            // on one line across four narrow segments.
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: SplitType.equal, label: Text('Equal')),
              ButtonSegment(value: SplitType.exact, label: Text('Exact')),
              ButtonSegment(value: SplitType.percentage, label: Text('%')),
              ButtonSegment(value: SplitType.shares, label: Text('Shares')),
            ],
            selected: {_splitType},
            onSelectionChanged: (s) => setState(() => _splitType = s.first),
          ),
          const SizedBox(height: 8),
          ..._buildSplitEditor(shares),
          const SizedBox(height: 8),
          if (result.error != null)
            Text(result.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: canSave ? () => _save(shares) : null,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save expense'),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSplitEditor(Map<String, int>? shares) {
    return [
      for (final m in widget.members)
        _splitType == SplitType.equal
            ? CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _participants.contains(m.id),
                title: Text(m.name),
                secondary: Text(_participants.contains(m.id) && shares != null
                    ? Money.format(shares[m.id] ?? 0, widget.currency)
                    : ''),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _participants.add(m.id);
                  } else {
                    _participants.remove(m.id);
                  }
                }),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(flex: 2, child: Text(m.name)),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _perMember[m.id],
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          isDense: true,
                          border: const OutlineInputBorder(),
                          suffixText: _splitType == SplitType.percentage
                              ? '%'
                              : (_splitType == SplitType.shares ? 'sh' : null),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 72,
                      child: Text(
                        shares != null
                            ? Money.format(shares[m.id] ?? 0, widget.currency)
                            : '',
                        textAlign: TextAlign.right,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
    ];
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/currencies.dart';
import '../../data/repositories/providers.dart';

/// Form to create a new group with its members and currency.
class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _nameController = TextEditingController();
  final _memberControllers = <TextEditingController>[
    TextEditingController(),
    TextEditingController(),
  ];
  String _currency = kDefaultCurrency;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    for (final c in _memberControllers) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _memberNames => _memberControllers
      .map((c) => c.text.trim())
      .where((n) => n.isNotEmpty)
      .toList();

  bool get _canSave =>
      _nameController.text.trim().isNotEmpty && _memberNames.isNotEmpty;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final id = await ref.read(groupRepositoryProvider).createGroup(
            name: _nameController.text.trim(),
            currencyCode: _currency,
            memberNames: _memberNames,
          );
      if (mounted) context.pushReplacement('/group/$id');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not create group: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New group')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Group name',
              hintText: 'Weekend trip, Flat 3B…',
              border: OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _currency,
            decoration: const InputDecoration(
              labelText: 'Currency',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final c in kCommonCurrencies)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => setState(() => _currency = v ?? kDefaultCurrency),
          ),
          const SizedBox(height: 24),
          Text('Members', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (var i = 0; i < _memberControllers.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _memberControllers[i],
                      decoration: InputDecoration(
                        labelText: 'Member ${i + 1}',
                        border: const OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  if (_memberControllers.length > 1)
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => setState(() {
                        _memberControllers.removeAt(i).dispose();
                      }),
                    ),
                ],
              ),
            ),
          TextButton.icon(
            onPressed: () => setState(
                () => _memberControllers.add(TextEditingController())),
            icon: const Icon(Icons.add),
            label: const Text('Add member'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _canSave && !_saving ? _save : null,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Create group'),
          ),
        ],
      ),
    );
  }
}

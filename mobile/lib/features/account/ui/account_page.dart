import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/pin_entry.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/account_repository.dart';

/// Your data: take a copy of everything, or delete it all (Principle 3).
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _exporting = false;

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    final sharer = context.read<FileSharer>();
    setState(() => _exporting = true);
    try {
      final path = await context.read<AccountRepository>().export();
      await sharer.share(path, subject: 'My Gym Capo data');
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _delete() async {
    final deleted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RepositoryProvider.value(
        value: context.read<AccountRepository>(),
        child: const _DeleteSheet(),
      ),
    );
    if (deleted == true && mounted) {
      await context.read<AuthCubit>().accountDeleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Your data')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            "It's yours. Take it with you, or take it away.",
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('📦  Take a copy', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  const Text(
                    'A zip with every workout, weigh-in, meal, chat and your body '
                    'photos, in files any computer can open.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('export_data'),
                    onPressed: _exporting ? null : _export,
                    icon: _exporting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded),
                    label: Text(
                      _exporting ? 'Packing it up…' : 'Export my data',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Brand.coral.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '🗑️  Delete my account',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Everything goes, now and for good: workouts, trackers, food, '
                    'photos, AI chats, and chats with a trainer (their copy too). '
                    'Export first if you want to keep anything.',
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    key: const Key('delete_account'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Brand.coral,
                    ),
                    onPressed: _delete,
                    child: const Text('Delete my account'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('Server status'),
            onTap: () => context.push(Routes.status),
          ),
        ],
      ),
    );
  }
}

class _DeleteSheet extends StatefulWidget {
  const _DeleteSheet();

  @override
  State<_DeleteSheet> createState() => _DeleteSheetState();
}

class _DeleteSheetState extends State<_DeleteSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm(String pin) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AccountRepository>().delete(pin);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.fieldErrors['pin'] ?? e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Enter your PIN to delete everything',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            const Text(
              "There's no undo. We'll miss you (and your squats).",
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            // The keypad fills the space it's given; a sheet has to give it some.
            SizedBox(
              height: 440,
              child: PinEntry(
                busy: _busy,
                error: _error,
                onCompleted: _confirm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

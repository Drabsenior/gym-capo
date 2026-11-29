import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/format.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/trainer.dart';
import '../logic/clients_cubit.dart';

/// A trainer's home: their code to hand out, and their clients.
class TrainerHomePage extends StatelessWidget {
  const TrainerHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ClientsCubit>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your clients'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => switch (v) {
              'status' => context.push(Routes.status),
              'data' => context.push(Routes.account),
              _ => context.read<AuthCubit>().logout(),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'data', child: Text('Your data')),
              PopupMenuItem(value: 'status', child: Text('Server status')),
              PopupMenuItem(
                key: Key('trainer_sign_out'),
                value: 'out',
                child: Text('Sign out'),
              ),
            ],
          ),
        ],
      ),
      body: BlocBuilder<ClientsCubit, Loadable<Clients>>(
        builder: (context, state) {
          final data = state.data;
          if (data == null) {
            return Center(
              child: state.error != null
                  ? Text(state.error!.message, textAlign: TextAlign.center)
                  : const CircularProgressIndicator(),
            );
          }
          return RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                _CodeCard(code: data.code, onReset: cubit.resetCode),
                const SizedBox(height: 16),
                if (data.clients.isEmpty)
                  const _NoClients()
                else
                  for (final c in data.clients) _ClientTile(client: c),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code, required this.onReset});

  final String code;
  final VoidCallback onReset;

  Future<void> _reset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Make a new code?'),
        content: const Text(
          'The old code stops working. Clients already connected stay '
          'connected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('New code'),
          ),
        ],
      ),
    );
    if (ok == true) onReset();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: Brand.heroGradient,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your code',
            style: text.titleSmall?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 4),
          SelectableText(
            code,
            key: const Key('trainer_code_value'),
            style: text.headlineMedium?.copyWith(
              color: Colors.white,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Clients type it on their Coach tab. Hand it out at the gym, over '
            'a macchiato, wherever.',
            style: text.bodySmall?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.lime,
                    foregroundColor: Brand.ink,
                  ),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Code copied 📋')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => _reset(context),
                  child: const Text('New code'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoClients extends StatelessWidget {
  const _NoClients();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      children: [
        const Text('🦗', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 8),
        Text(
          'No clients yet. Very peaceful. Too peaceful.',
          key: const Key('no_clients'),
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        const Text(
          'Share your code and they show up here.',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

class _ClientTile extends StatelessWidget {
  const _ClientTile({required this.client});

  final ClientCard client;

  @override
  Widget build(BuildContext context) {
    final c = client;
    final theme = Theme.of(context);
    final preview = c.last == null
        ? 'Joined ${shortDate(c.connectedAt)} · no messages yet'
        : '${c.last!.fromMe ? 'You: ' : ''}${c.last!.body}';
    final shares = [
      if (c.sharing.workouts) '🏋️',
      if (c.sharing.weight) '⚖️',
      if (c.sharing.food) '🍽️',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        key: Key('client_${c.linkId}'),
        onTap: () => context.push(
          Routes.client(c.linkId),
          extra: (context.read<ClientsCubit>(), c),
        ),
        leading: CircleAvatar(
          backgroundColor: Brand.violet,
          child: Text(
            c.name.characters.first,
            style: const TextStyle(color: Colors.white),
          ),
        ),
        title: Text(c.name, style: theme.textTheme.titleMedium),
        subtitle: Text(
          preview,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: c.unread > 0
              ? const TextStyle(fontWeight: FontWeight.w700)
              : null,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (c.unread > 0)
              Badge(
                key: Key('client_unread_${c.linkId}'),
                label: Text('${c.unread}'),
                backgroundColor: Brand.violet,
              ),
            Text(
              shares.isEmpty ? '🔒' : shares.join(' '),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/state/loadable.dart';
import '../data/trainer.dart';
import '../logic/coaching_cubit.dart';
import 'chat_view.dart';
import 'sharing_switches.dart';

const memberQuickReplies = [
  '💪 Done today’s workout',
  '😮‍💨 That one was tough',
  '🤕 Something hurts',
  '❓ Quick question',
];

/// The member's chat with their trainer, plus what they share and the way
/// out.
class MemberChatPage extends StatefulWidget {
  const MemberChatPage({super.key});

  @override
  State<MemberChatPage> createState() => _MemberChatPageState();
}

class _MemberChatPageState extends State<MemberChatPage> {
  late final CoachingCubit _coaching = context.read<CoachingCubit>();

  @override
  void initState() {
    super.initState();
    _coaching
      ..chatOpen = true
      ..seen();
  }

  @override
  void dispose() {
    _coaching.chatOpen = false;
    super.dispose();
  }

  void _sharing(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: _coaching,
        child: BlocBuilder<CoachingCubit, Loadable<Coaching?>>(
          builder: (context, _) {
            final c = _coaching.state.data;
            if (c == null) return const SizedBox.shrink();
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'What ${c.trainerName} can see',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    SharingSwitches(
                      sharing: c.sharing,
                      trainerName: c.trainerName,
                      onChanged: _coaching.share,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _end(BuildContext context, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('End coaching with $name?'),
        content: Text(
          '$name stops seeing anything you shared, straight away. The chat '
          'stays here, read-only. You can connect again with a code later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            key: const Key('end_coaching_confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End it'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await _coaching.end();
      if (context.mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final coaching = _coaching.state.data;
    final name = coaching?.trainerName ?? 'your trainer';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(name), const LiveSubtitle()],
        ),
        actions: [
          IconButton(
            key: const Key('trainer_sharing'),
            tooltip: 'What $name can see',
            onPressed: () => _sharing(context),
            icon: const Icon(Icons.visibility_rounded),
          ),
          PopupMenuButton<String>(
            key: const Key('trainer_menu'),
            onSelected: (_) => _end(context, name),
            itemBuilder: (_) => const [
              PopupMenuItem(
                key: Key('end_coaching'),
                value: 'end',
                child: Text('End coaching'),
              ),
            ],
          ),
        ],
      ),
      body: ChatView(otherName: name, quickReplies: memberQuickReplies),
    );
  }
}

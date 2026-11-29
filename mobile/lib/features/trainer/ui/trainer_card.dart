import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/state/loadable.dart';
import '../../../core/theme/app_theme.dart';
import '../data/trainer.dart';
import '../logic/coaching_cubit.dart';

/// On the Coach tab: the human trainer (with unread count) or a way to
/// connect one. Hidden until we know which.
class TrainerCard extends StatelessWidget {
  const TrainerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CoachingCubit, Loadable<Coaching?>>(
      builder: (context, state) {
        if (state.isFirstLoad || (state.data == null && state.error != null)) {
          return const SizedBox.shrink();
        }
        final c = state.data;
        final cubit = context.read<CoachingCubit>();
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Material(
            color: c == null
                ? theme.colorScheme.surfaceContainerHigh
                : Brand.lime.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              key: Key(c == null ? 'trainer_connect_card' : 'trainer_card'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => context.push(
                c == null ? Routes.trainerConnect : Routes.trainerChat,
                extra: cubit,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Text(
                      c == null ? '🤝' : '🧑‍🏫',
                      style: const TextStyle(fontSize: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        c == null
                            ? 'Got a human trainer? Connect with their code'
                            : 'Chat with ${c.trainerName}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (c != null && c.unread > 0)
                      Badge(
                        key: const Key('trainer_unread'),
                        label: Text('${c.unread} new'),
                        backgroundColor: Brand.violet,
                      ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

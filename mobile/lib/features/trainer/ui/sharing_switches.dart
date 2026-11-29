import 'package:flutter/material.dart';

import '../data/trainer.dart';

/// The three things a member can let their trainer see, each with what it
/// means in plain words.
class SharingSwitches extends StatelessWidget {
  const SharingSwitches({
    super.key,
    required this.sharing,
    required this.onChanged,
    required this.trainerName,
  });

  final Sharing sharing;
  final ValueChanged<Sharing> onChanged;
  final String trainerName;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const Key('share_workouts'),
          contentPadding: EdgeInsets.zero,
          title: const Text('🏋️ Workouts & steps'),
          subtitle: const Text('Sessions, sets, personal records, daily steps'),
          value: sharing.workouts,
          onChanged: (v) => onChanged(sharing.copyWith(workouts: v)),
        ),
        SwitchListTile(
          key: const Key('share_weight'),
          contentPadding: EdgeInsets.zero,
          title: const Text('⚖️ Weight & goal'),
          subtitle: const Text('Weigh-ins, trend and your target'),
          value: sharing.weight,
          onChanged: (v) => onChanged(sharing.copyWith(weight: v)),
        ),
        SwitchListTile(
          key: const Key('share_food'),
          contentPadding: EdgeInsets.zero,
          title: const Text('🍽️ Food'),
          subtitle: const Text('Daily calories and protein'),
          value: sharing.food,
          onChanged: (v) => onChanged(sharing.copyWith(food: v)),
        ),
        const SizedBox(height: 8),
        Text(
          '🔒 Never shared: body photos, supplements and diet changes, and '
          'your chats with the AI coach. Switch anything off and $trainerName '
          'stops seeing it straight away.',
          style: small,
        ),
      ],
    );
  }
}

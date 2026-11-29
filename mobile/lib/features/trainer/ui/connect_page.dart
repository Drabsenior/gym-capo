import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../logic/coaching_cubit.dart';
import '../logic/connect_cubit.dart';
import 'sharing_switches.dart';

/// Code → who it is and what to share → connected.
class ConnectPage extends StatelessWidget {
  const ConnectPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ConnectCubit, ConnectState>(
      listenWhen: (a, b) => a.stage != b.stage,
      listener: (context, state) {
        if (state.stage == ConnectStage.done && state.coaching != null) {
          context.read<CoachingCubit>().connected(state.coaching!);
        }
      },
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('Your trainer')),
        body: SafeArea(
          child: switch (state.stage) {
            ConnectStage.code => _CodeStep(state: state),
            ConnectStage.confirm => _ConfirmStep(state: state),
            ConnectStage.done => _Done(name: state.trainerName!),
          },
        ),
      ),
    );
  }
}

class _CodeStep extends StatefulWidget {
  const _CodeStep({required this.state});

  final ConnectState state;

  @override
  State<_CodeStep> createState() => _CodeStepState();
}

class _CodeStepState extends State<_CodeStep> {
  final _field = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (text != null && mounted) _set(text);
  }

  void _set(String text) {
    final cubit = context.read<ConnectCubit>()..setCode(text);
    _field.value = TextEditingValue(
      text: cubit.state.code,
      selection: TextSelection.collapsed(offset: cubit.state.code.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.state;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('🤝', style: TextStyle(fontSize: 52)),
        const SizedBox(height: 8),
        Text('Got a trainer?', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Ask them for their Gym Capo code. It looks like CAPO-7K2Q9M.',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 28),
        // Six boxes over an invisible text field: tapping anywhere types.
        GestureDetector(
          onTap: _focus.requestFocus,
          child: Row(
            children: [
              Text('CAPO-', style: theme.textTheme.titleLarge),
              const SizedBox(width: 6),
              for (var i = 0; i < ConnectCubit.length; i++)
                Expanded(
                  child: Container(
                    height: 52,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        width: 2,
                        color: i == s.code.length
                            ? Brand.violet
                            : theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Text(
                      i < s.code.length ? s.code[i] : '',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 1,
          child: Opacity(
            opacity: 0,
            child: TextField(
              key: const Key('trainer_code'),
              controller: _field,
              focusNode: _focus,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: _set,
            ),
          ),
        ),
        if (s.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              s.error!,
              key: const Key('trainer_code_error'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('trainer_code_paste'),
                onPressed: s.busy ? null : _paste,
                icon: const Icon(Icons.content_paste_rounded),
                label: const Text('Paste a code'),
              ),
            ),
            if (s.busy)
              const Padding(
                padding: EdgeInsets.only(left: 16),
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ConfirmStep extends StatelessWidget {
  const _ConfirmStep({required this.state});

  final ConnectState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ConnectCubit>();
    final theme = Theme.of(context);
    final name = state.trainerName!;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: Brand.violet,
          child: Text(
            name.characters.first,
            style: const TextStyle(color: Colors.white, fontSize: 30),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Connect with $name?',
          key: const Key('trainer_confirm_name'),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'You can chat either way. Pick what $name can see. Everything starts '
          'off, and you can change it any time.',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        SharingSwitches(
          sharing: state.sharing,
          trainerName: name,
          onChanged: (s) => cubit.toggle(
            workouts: s.workouts,
            weight: s.weight,
            food: s.food,
          ),
        ),
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              state.error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('trainer_connect'),
          onPressed: state.busy ? null : cubit.connect,
          child: Text('Connect with $name'),
        ),
        TextButton(
          onPressed: state.busy ? null : cubit.back,
          child: const Text('Wrong person? Enter another code'),
        ),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '🎉',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 56),
          ),
          Text(
            "You're in $name's crew",
            key: const Key('trainer_connected'),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'No more excuses. Well, fewer.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 28),
          FilledButton(
            key: const Key('trainer_say_hi'),
            onPressed: () => context.pushReplacement(
              Routes.trainerChat,
              extra: context.read<CoachingCubit>(),
            ),
            child: const Text('Say selam 👋'),
          ),
        ],
      ),
    );
  }
}

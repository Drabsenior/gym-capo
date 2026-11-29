import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../data/coach.dart';
import '../logic/coach_cubit.dart';
import '../../trainer/ui/trainer_card.dart';

/// Questions one tap away, so most chats need no typing at all.
const coachSuggestions = [
  "How's my bench progressing? 🏋️",
  'Am I on track with my weight? ⚖️',
  'What should I do today? 📋',
  'How are my steps? 👟',
  'How close are my milestones? 🏆',
  'What did I do recently? 🗓️',
];

class CoachPage extends StatefulWidget {
  const CoachPage({super.key});

  @override
  State<CoachPage> createState() => _CoachPageState();
}

class _CoachPageState extends State<CoachPage> {
  final _input = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<CoachCubit>().open();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send([String? text]) {
    final cubit = context.read<CoachCubit>();
    final question = text ?? _input.text;
    // While the coach is answering, keep what's typed for afterwards.
    if (question.trim().isEmpty || cubit.state.replying) return;
    cubit.send(question);
    if (text == null) _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<CoachCubit, CoachState>(
          builder: (context, state) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Coach',
                              style: theme.textTheme.headlineMedium,
                            ),
                            Text(
                              'Reads your data, not the internet.',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (state.practice)
                        const Tooltip(
                          message:
                              'A scripted coach that answers from your real data. A real AI comes later.',
                          child: Chip(label: Text('🧪 Practice')),
                        ),
                      IconButton(
                        tooltip: 'New chat',
                        onPressed: state.replying
                            ? null
                            : context.read<CoachCubit>().newChat,
                        icon: const Icon(Icons.add_comment_rounded),
                      ),
                    ],
                  ),
                ),
                const TrainerCard(),
                Expanded(
                  child: _Messages(state: state, onAsk: _send),
                ),
                if (state.items.isNotEmpty)
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final s in coachSuggestions)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              label: Text(s),
                              onPressed: state.replying ? null : () => _send(s),
                            ),
                          ),
                      ],
                    ),
                  ),
                _InputBar(
                  controller: _input,
                  // Typing stays open while the coach answers (so the next
                  // question can be ready); only sending waits.
                  enabled: state.conversationId != null,
                  canSend: !state.replying,
                  onSend: _send,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages({required this.state, required this.onAsk});

  final CoachState state;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (state.loading && state.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(state.error!.message, textAlign: TextAlign.center),
        ),
      );
    }
    if (state.items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
        children: [
          const Center(child: Text('🧢', style: TextStyle(fontSize: 64))),
          const SizedBox(height: 8),
          Text(
            'Ask me about your training',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Every number I tell you comes from your own logs.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final s in coachSuggestions)
                ActionChip(label: Text(s), onPressed: () => onAsk(s)),
            ],
          ),
        ],
      );
    }

    // Reversed, so the list sits at the bottom and new messages push up.
    final items = state.items.reversed.toList();
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: items.length,
      itemBuilder: (context, i) => _Bubble(item: items[i]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.item});

  final ChatItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mine = item.role == ChatRole.user;
    final safety = item.safety != null;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Container(
          key: mine ? null : const Key('coach_bubble'),
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: mine ? scheme.primary : scheme.surfaceContainer,
            border: safety
                ? Border.all(color: Brand.violetBright, width: 2)
                : null,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(mine ? 20 : 6),
              bottomRight: Radius.circular(mine ? 6 : 20),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (safety)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '💜 Safety first',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              for (final tool in item.tools)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '🔎 $tool',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
              if (item.text.isEmpty && item.streaming)
                const _Typing()
              else
                Text(
                  item.text,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: mine
                        ? Colors.white
                        : item.failed
                        ? scheme.error
                        : scheme.onSurface,
                    height: 1.35,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three bouncing dots while the coach thinks.
class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Row(
        key: const Key('coach_typing'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Transform.translate(
                offset: Offset(
                  0,
                  -4 *
                      (((_controller.value * 3 - i) % 3) < 1
                          ? 1 - ((_controller.value * 3 - i) % 1)
                          : 0),
                ),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.canSend,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool canSend;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('coach_input'),
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: 'Ask your coach…',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const Key('coach_send'),
            tooltip: 'Send',
            onPressed: enabled && canSend ? onSend : null,
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ],
      ),
    );
  }
}

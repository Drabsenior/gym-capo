import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/realtime/live.dart';
import '../../../core/theme/app_theme.dart';
import '../data/trainer.dart';
import '../logic/chat_cubit.dart';

/// The chat body for both sides: messages, "typing…", quick replies, and
/// the composer. Who "they" are is only a name here.
class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.otherName,
    required this.quickReplies,
    this.onSent,
  });

  final String otherName;

  /// One-tap messages shown while the box is empty.
  final List<String> quickReplies;
  final ValueChanged<String>? onSent;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send([String? text]) {
    final body = (text ?? _input.text).trim();
    if (body.isEmpty) return;
    context.read<ChatCubit>().send(body);
    widget.onSent?.call(body);
    if (text == null) _input.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ChatCubit>();
    return BlocBuilder<ChatCubit, ChatState>(
      builder: (context, state) {
        if (state.loading && state.messages.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final mine = state.messages.where((m) => m.senderId == cubit.meId);
        final lastSeenId = mine
            .where((m) => m.readAt != null)
            .map((m) => m.id)
            .fold<int?>(null, (a, b) => a == null || b > a ? b : a);
        final reversed = state.messages.reversed.toList();

        return Column(
          children: [
            if (state.error != null && state.messages.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(state.error!.message, textAlign: TextAlign.center),
              ),
            Expanded(
              child: state.messages.isEmpty
                  ? _Empty(name: widget.otherName)
                  : ListView.builder(
                      key: const Key('chat_list'),
                      reverse: true, // newest at the bottom, keyboard-friendly
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      itemCount: reversed.length + (state.hasMore ? 1 : 0),
                      itemBuilder: (context, i) {
                        if (i == reversed.length) {
                          return Center(
                            child: TextButton(
                              onPressed: state.loadingOlder
                                  ? null
                                  : cubit.loadOlder,
                              child: const Text('Earlier messages'),
                            ),
                          );
                        }
                        final m = reversed[i];
                        return _Bubble(
                          message: m,
                          mine: m.senderId == cubit.meId,
                          seen: m.id == lastSeenId,
                          onRetry: () => cubit.retry(m),
                        );
                      },
                    ),
            ),
            if (state.otherTyping)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${widget.otherName} is typing…',
                    key: const Key('chat_typing'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            if (state.ended)
              Container(
                key: const Key('chat_ended'),
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: const SafeArea(
                  top: false,
                  child: Text(
                    'This coaching has ended. The chat stays here, read-only.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else ...[
              if (_input.text.isEmpty)
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final q in widget.quickReplies)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            label: Text(q),
                            onPressed: () => _send(q),
                          ),
                        ),
                    ],
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('chat_input'),
                          controller: _input,
                          minLines: 1,
                          maxLines: 5,
                          maxLength: 2000,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Message',
                            counterText: '',
                          ),
                          onChanged: (_) {
                            cubit.typing();
                            setState(() {});
                          },
                        ),
                      ),
                      IconButton.filled(
                        key: const Key('chat_send'),
                        tooltip: 'Send',
                        onPressed: _input.text.trim().isEmpty ? null : _send,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('👋', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 8),
          Text(
            'Say selam to $name.',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Messages go both ways, live.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.seen,
    required this.onRetry,
  });

  final ChatMessage message;
  final bool mine;

  /// The newest of my messages the other side has read: "Seen" goes here.
  final bool seen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = message;
    final time = TimeOfDay.fromDateTime(m.sentAt).format(context);
    final status = m.failed
        ? "Didn't send · tap to retry"
        : m.sending
        ? 'Sending…'
        : seen
        ? '$time · Seen'
        : time;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: m.failed ? onRetry : null,
        child: Container(
          key: Key('bubble_${m.id}'),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: m.failed
                ? Brand.coral.withValues(alpha: 0.2)
                : mine
                ? Brand.violet
                : theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                m.body,
                style: TextStyle(
                  color: mine && !m.failed ? Colors.white : null,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                status,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: mine && !m.failed
                      ? Colors.white70
                      : theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "● Live" / "Connecting…" / "Auto-refreshing" under a name.
class LiveSubtitle extends StatelessWidget {
  const LiveSubtitle({super.key});

  @override
  Widget build(BuildContext context) {
    final live = context.select((ChatCubit c) => c.state.live);
    final (color, text) = switch (live) {
      LiveStatus.live => (Brand.lime, 'Live'),
      LiveStatus.connecting => (Brand.sun, 'Connecting…'),
      LiveStatus.offline => (Colors.grey, 'Auto-refreshing'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 9, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            key: const Key('live_status'),
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

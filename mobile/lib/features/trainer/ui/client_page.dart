import 'package:flutter/material.dart';

import '../data/trainer.dart';
import '../logic/clients_cubit.dart';
import 'chat_view.dart';
import 'client_progress_view.dart';

const trainerQuickReplies = [
  '🔥 Great work this week',
  'How did that feel?',
  'Rest day today 😴',
  'Drink some water 💧',
];

/// One client, for their trainer: the chat and what they share.
class ClientPage extends StatefulWidget {
  const ClientPage({super.key, required this.client, required this.clients});

  final ClientCard client;
  final ClientsCubit clients;

  @override
  State<ClientPage> createState() => _ClientPageState();
}

class _ClientPageState extends State<ClientPage> {
  @override
  void initState() {
    super.initState();
    widget.clients.opened(widget.client.linkId);
  }

  @override
  void dispose() {
    widget.clients.closed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(c.name), const LiveSubtitle()],
          ),
          bottom: const TabBar(
            tabs: [
              Tab(key: Key('tab_chat'), text: '💬 Chat'),
              Tab(key: Key('tab_progress'), text: '📊 Progress'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ChatView(
              otherName: c.name.split(' ').first,
              quickReplies: trainerQuickReplies,
              onSent: (body) => widget.clients.sentIn(c.linkId, body),
            ),
            const ClientProgressView(),
          ],
        ),
      ),
    );
  }
}

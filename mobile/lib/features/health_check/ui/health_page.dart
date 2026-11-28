import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/env.dart';
import '../data/health_status.dart';
import '../logic/health_cubit.dart';

class HealthPage extends StatelessWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Server status')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.read<HealthCubit>().load(),
        tooltip: 'Check again',
        child: const Icon(Icons.refresh),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          // The widget only draws; loading and error handling live in the
          // cubit. A switch over the sealed state must cover every case.
          child: BlocBuilder<HealthCubit, HealthState>(
            builder: (context, state) => switch (state) {
              HealthLoading() => const CircularProgressIndicator(),
              HealthLoaded(:final status) => _StatusView(status: status),
              HealthUnreachable() => const _Unreachable(),
            },
          ),
        ),
      ),
    );
  }
}

class _StatusView extends StatelessWidget {
  const _StatusView({required this.status});

  final HealthStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          status.isHealthy ? Icons.check_circle : Icons.warning_amber,
          size: 64,
          color: status.isHealthy ? Colors.green : Colors.orange,
        ),
        const SizedBox(height: 16),
        Text(
          status.isHealthy ? 'API is healthy' : 'API is degraded',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        for (final check in status.checks.entries)
          ListTile(
            dense: true,
            leading: Icon(
              check.value ? Icons.check : Icons.close,
              color: check.value ? Colors.green : Colors.red,
            ),
            title: Text(check.key),
          ),
      ],
    );
  }
}

class _Unreachable extends StatelessWidget {
  const _Unreachable();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off, size: 64, color: Colors.red),
        const SizedBox(height: 16),
        Text(
          "Can't reach the API",
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Tried ${Env.apiBaseUrl}/health — is `sail up` running?',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../data/operations_repository.dart';

class AppointmentDashboardScreen extends ConsumerStatefulWidget {
  const AppointmentDashboardScreen({super.key});

  @override
  ConsumerState<AppointmentDashboardScreen> createState() =>
      _AppointmentDashboardScreenState();
}

class _AppointmentDashboardScreenState
    extends ConsumerState<AppointmentDashboardScreen> {
  late final OperationsRepository repo;
  Future<List<dynamic>>? future;

  @override
  void initState() {
    super.initState();
    repo = OperationsRepository(ref.read(apiClientProvider));
    future = repo.appointments();
  }

  void reload() {
    setState(() => future = repo.appointments());
  }

  Future<void> refreshAppointments() async {
    final request = repo.appointments();
    setState(() => future = request);
    await request;
  }

  Future<void> update(String id, String status) async {
    try {
      await repo.updateAppointment(id, status);
      if (!mounted) return;
      reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Appointment updated: $status')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update appointment: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appointments'),
        actions: [
          IconButton(
            tooltip: 'Appointment availability settings',
            onPressed: () => context.push('/appointments/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Unable to load appointments: ${snapshot.error}'),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: reload, child: const Text('Retry')),
                  ],
                ),
              ),
            );
          }

          final rows = snapshot.data ?? const [];
          return RefreshIndicator(
            onRefresh: refreshAppointments,
            child: rows.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 140),
                      Center(child: Text('No appointments found')),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final appointment = Map<String, dynamic>.from(
                        rows[index] as Map,
                      );
                      final id = appointment['id']?.toString() ?? '';
                      final status = appointment['status']?.toString() ?? '';

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${appointment['serviceName'] ?? 'Service'} · $status · ${appointment['referenceCode'] ?? ''}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '${appointment['customerName'] ?? 'Customer'} · '
                                '${appointment['customerPhone'] ?? ''}',
                              ),
                              Text(
                                '${appointment['startAt'] ?? ''} – '
                                '${appointment['endAt'] ?? ''}',
                              ),
                              if (status == 'PENDING')
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: id.isEmpty
                                          ? null
                                          : () => update(id, 'APPROVED'),
                                      child: const Text('Approve'),
                                    ),
                                    TextButton(
                                      onPressed: id.isEmpty
                                          ? null
                                          : () => update(id, 'REJECTED'),
                                      child: const Text('Reject'),
                                    ),
                                  ],
                                ),
                              if (status == 'APPROVED' ||
                                  status == 'RESCHEDULED')
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: id.isEmpty
                                          ? null
                                          : () => update(id, 'COMPLETED'),
                                      child: const Text('Complete'),
                                    ),
                                    TextButton(
                                      onPressed: id.isEmpty
                                          ? null
                                          : () => update(id, 'NO_SHOW'),
                                      child: const Text('No-show'),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}

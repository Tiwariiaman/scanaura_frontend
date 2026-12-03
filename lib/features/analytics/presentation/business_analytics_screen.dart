import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_providers.dart';
import '../data/analytics_repository.dart';

final analyticsRepositoryProvider = Provider(
  (ref) => AnalyticsRepository(ref.read(apiClientProvider)),
);

class BusinessAnalyticsScreen extends ConsumerStatefulWidget {
  const BusinessAnalyticsScreen({super.key});
  @override
  ConsumerState<BusinessAnalyticsScreen> createState() =>
      _BusinessAnalyticsScreenState();
}

class _BusinessAnalyticsScreenState
    extends ConsumerState<BusinessAnalyticsScreen> {
  late Future<Map<String, dynamic>> _future;
  void _load() {
    final now = DateTime.now();
    _future = ref
        .read(analyticsRepositoryProvider)
        .summary(DateTime(now.year, now.month, 1), now);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Business analytics'),
      actions: [
        IconButton(
          onPressed: () => setState(_load),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (c, s) {
        if (s.hasError)
          return Center(child: Text('Unable to load analytics: ${s.error}'));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final data = s.data!;
        final events = Map<String, dynamic>.from(data['events'] as Map? ?? {});
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Total events: ${data['totalEvents'] ?? 0}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            ...events.entries.map(
              (e) => Card(
                child: ListTile(
                  title: Text(e.key.replaceAll('_', ' ')),
                  trailing: Text('${e.value}'),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

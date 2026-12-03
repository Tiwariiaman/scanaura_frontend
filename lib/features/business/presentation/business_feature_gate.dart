import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'providers/business_notifier.dart';
import 'business_feature_policy.dart';
import '../../subscription/presentation/providers/subscription_notifier.dart';

class BusinessFeatureGate extends ConsumerWidget {
  const BusinessFeatureGate({required this.featureKey, required this.child, super.key});
  final String featureKey;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(businessNotifierProvider).business;
    final subscription = ref.watch(subscriptionNotifierProvider).subscription;
    final plan = subscription?.planName;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final endDate = subscription == null ? null : DateTime(subscription.endDate.year, subscription.endDate.month, subscription.endDate.day);
    final subscriptionActive = subscription != null &&
        (subscription.status.name == 'active' || subscription.status.name == 'trial') &&
        endDate != null && !endDate.isBefore(todayDate);
    final allowed = subscriptionActive && switch (featureKey) {
      'FULL_ORDERING' => BusinessFeaturePolicy.getFullOrdering(business, plan),
      'APPOINTMENTS' => BusinessFeaturePolicy.getAppointments(business, plan),
      'QUEUE_MANAGEMENT' => BusinessFeaturePolicy.getQueue(business, plan),
      'HOTEL_OPERATIONS' => BusinessFeaturePolicy.getHotelOperations(business, plan),
      _ => false,
    };
    if (allowed) return child;
    final hotel = featureKey == 'HOTEL_OPERATIONS';
    final planName = hotel ? 'Hotel Pro' : 'Plus';
    return Scaffold(
      appBar: AppBar(title: Text(hotel ? 'Hotel operations' : 'Feature locked')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 56),
              const SizedBox(height: 16),
              Text('$planName plan required', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(hotel ? 'Hotel operations are available only with the Hotel Pro yearly subscription.' : 'Upgrade to Plus to unlock in-app ordering, appointments and queue management.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(onPressed: () => context.go('/subscription'), child: const Text('View subscription plans')),
            ],
          ),
        ),
      ),
    );
  }
}

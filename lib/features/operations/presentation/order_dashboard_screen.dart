import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/providers/app_providers.dart';
import '../../ordering/presentation/order_receipt_screen.dart';
import '../../payment/presentation/payment_settings_screen.dart';
import '../data/operations_repository.dart';

class OrderDashboardScreen extends ConsumerStatefulWidget {
  const OrderDashboardScreen({super.key});

  @override
  ConsumerState<OrderDashboardScreen> createState() => _OrderDashboardScreenState();
}

class _OrderDashboardScreenState extends ConsumerState<OrderDashboardScreen> {
  late final OperationsRepository repo;
  Future<Map<String, dynamic>>? future;
  final Set<String> _updatingOrderIds = <String>{};

  @override
  void initState() {
    super.initState();
    repo = OperationsRepository(ref.read(apiClientProvider));
    future = repo.orderDashboard();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final status = await Permission.notification.status;
        if (!status.isGranted && !status.isPermanentlyDenied) await Permission.notification.request();
      } catch (_) { /* Platform may not expose notification permission. */ }
    });
  }

  void reload() {
    final request = repo.orderDashboard();
    if (!mounted) return;
    setState(() { future = request; });
  }

  Future<void> refreshOrders() async {
    final request = repo.orderDashboard();
    if (!mounted) return;
    // setState callbacks must be synchronous and return void. Returning the
    // Future from an assignment expression triggers Flutter's setState error.
    setState(() { future = request; });
    await request;
  }

  String _businessType(Map<String, dynamic> order, [String fallback = 'OTHER']) =>
      (order['businessType']?.toString() ?? fallback).toUpperCase();

  String _completionLabel(Map<String, dynamic> order, String businessType) {
    final fulfilment = order['fulfilmentType']?.toString().toUpperCase() ?? '';
    if (fulfilment == 'DELIVERY') return 'Delivered';
    if (fulfilment == 'PICKUP') return 'Picked up';
    if (businessType == 'FOOD') return 'Served successfully';
    if (businessType == 'HOTEL') return 'Served successfully';
    return 'Completed';
  }

  String _statusLabel(Map<String, dynamic> order, String businessType) {
    final status = order['status']?.toString().toUpperCase() ?? 'UNKNOWN';
    return switch (status) {
      'PENDING' => 'Awaiting acceptance',
      'ACCEPTED' => 'Accepted',
      'PREPARING' => 'Preparing',
      'READY' => 'Ready for pickup',
      'OUT_FOR_DELIVERY' => 'On the way',
      'COMPLETED' => _completionLabel(order, businessType),
      'REJECTED' => 'Rejected',
      'CANCELLED' => 'Cancelled',
      _ => status.replaceAll('_', ' '),
    };
  }

  String _actionLabel(String status, Map<String, dynamic> order, String businessType) =>
      switch (status) {
        'ACCEPTED' => 'Accept order',
        'REJECTED' => 'Reject',
        'PREPARING' => 'Start preparing',
        'READY' => 'Ready for pickup',
        'OUT_FOR_DELIVERY' => 'Mark on the way',
        'COMPLETED' => _completionLabel(order, businessType),
        _ => status.replaceAll('_', ' '),
      };

  List<String> _nextStatuses(Map<String, dynamic> order, String businessType) {
    final status = order['status']?.toString().toUpperCase() ?? 'UNKNOWN';
    final fulfilment = order['fulfilmentType']?.toString().toUpperCase() ?? '';
    final delivery = fulfilment == 'DELIVERY';
    final pickup = fulfilment == 'PICKUP';
    final foodOrHotel = businessType == 'FOOD' || businessType == 'HOTEL';

    return switch (status) {
      'PENDING' => const ['ACCEPTED', 'REJECTED'],
      'ACCEPTED' => foodOrHotel
          ? const ['PREPARING']
          : delivery
              ? const ['OUT_FOR_DELIVERY']
              : pickup
                  ? const ['READY']
                  : const ['COMPLETED'],
      'PREPARING' => delivery ? const ['OUT_FOR_DELIVERY'] : const ['COMPLETED'],
      'READY' || 'OUT_FOR_DELIVERY' => const ['COMPLETED'],
      _ => const [],
    };
  }

  Future<void> _changeStatus(
    String id,
    String status,
    Map<String, dynamic> order,
    String businessType,
  ) async {
    if (status == 'REJECTED') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Reject this order?'),
          content: Text('Order ${order['orderNumber'] ?? ''} will be marked as rejected and the customer will see the update.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep order')),
            FilledButton.tonal(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Reject order')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (_updatingOrderIds.contains(id)) return;
    setState(() => _updatingOrderIds.add(id));
    try {
      // The mutation is successful when the API returns 2xx. Do not parse its
      // optional response body as dashboard data; some deployments return a
      // different ApiResponse payload even though the update has committed.
      await repo.updateOrderStatus(id, status);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(status == 'REJECTED'
            ? 'Order rejected.'
            : '${_actionLabel(status, order, businessType)} successfully.'),
        behavior: SnackBarBehavior.floating,
      ));

      // Trigger a fresh server read immediately after the successful update.
      // A failed refresh is shown separately and never reported as a failed update.
      final refresh = repo.orderDashboard();
      setState(() { future = refresh; });
      try {
        await refresh;
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Order updated. The dashboard could not refresh; pull down to retry.'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (error) {
      // Some API deployments have returned a 4xx after the status transaction
      // was already committed. Reconcile against the authoritative dashboard
      // before showing a failure toast; the target status is the source of truth.
      try {
        final latest = await repo.orderDashboard();
        final latestOrders = (latest['recentOrders'] as List?) ?? const [];
        final alreadyApplied = latestOrders.whereType<Map>().any((raw) {
          final value = Map<String, dynamic>.from(raw);
          return value['id']?.toString() == id &&
              value['status']?.toString().toUpperCase() == status.toUpperCase();
        });
        if (alreadyApplied) {
          if (!mounted) return;
          setState(() { future = Future<Map<String, dynamic>>.value(latest); });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${_actionLabel(status, order, businessType)} successfully. Dashboard synced.'),
            behavior: SnackBarBehavior.floating,
          ));
          return;
        }
      } catch (_) {
        // If reconciliation also fails, preserve the original mutation error.
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Order update failed: $error'),
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _updatingOrderIds.remove(id));
    }
  }

  Widget _statCard(BuildContext context, String title, int value, IconData icon) =>
      SizedBox(
        width: 155,
        child: Card(
          elevation: 0,
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon),
              const SizedBox(height: 9),
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              Text('$value', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
            ]),
          ),
        ),
      );

  Widget _buildStatusCards(BuildContext context, Map<String, dynamic> counts, String businessType) {
    int count(List<String> keys) => keys.fold<int>(0,
        (sum, key) => sum + ((counts[key] as num?)?.toInt() ?? 0));
    final pending = count(const ['PENDING']);
    final accepted = count(const ['ACCEPTED']);
    final preparing = count(const ['PREPARING']);
    final ready = count(const ['READY']);
    final onWay = count(const ['OUT_FOR_DELIVERY']);
    final completed = count(const ['COMPLETED']);
    final values = businessType == 'FOOD'
        ? <(String, int, IconData)>[
            ('Needs action', pending, Icons.notifications_active_outlined),
            ('Accepted', accepted, Icons.thumb_up_alt_outlined),
            ('Preparing', preparing, Icons.soup_kitchen_outlined),
            ('On the way', onWay, Icons.delivery_dining_outlined),
            ('Served / delivered', completed, Icons.task_alt_rounded),
          ]
        : businessType == 'HOTEL'
            ? <(String, int, IconData)>[
                ('Needs action', pending, Icons.notifications_active_outlined),
                ('Accepted', accepted, Icons.thumb_up_alt_outlined),
                ('Preparing', preparing, Icons.room_service_outlined),
                ('Completed', completed, Icons.task_alt_rounded),
              ]
            : <(String, int, IconData)>[
                ('Needs action', pending, Icons.notifications_active_outlined),
                ('Accepted', accepted, Icons.thumb_up_alt_outlined),
                ('On the way', onWay + ready, Icons.local_shipping_outlined),
                ('Delivered', completed, Icons.check_circle_outline),
              ];
    return Wrap(spacing: 8, runSpacing: 8, children: values
        .map((entry) => _statCard(context, entry.$1, entry.$2, entry.$3))
        .toList());
  }

  Widget _buildOrderCard(BuildContext context, Map<String, dynamic> order, String businessType) {
    final id = order['id']?.toString();
    final number = order['orderNumber']?.toString() ?? 'Order';
    final name = order['customerName']?.toString() ?? 'Customer';
    final fulfilment = order['fulfilmentType']?.toString() ?? 'N/A';
    final status = order['status']?.toString() ?? 'UNKNOWN';
    final payment = order['paymentMethod']?.toString() ?? 'N/A';
    final paymentStatus = order['paymentStatus']?.toString() ?? 'N/A';
    final total = order['grandTotal']?.toString() ?? '0.00';
    final created = order['createdAt']?.toString() ?? '';
    final date = created.length >= 16 ? created.substring(0, 16).replaceFirst('T', ' ') : created;
    final next = _nextStatuses(order, businessType);
    final isPending = status == 'PENDING';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: .45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 43, height: 43,
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.receipt_long_rounded, color: Theme.of(context).colorScheme.onPrimaryContainer)),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$number · $name', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text('$fulfilment  ·  $date', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ])),
            _statusChip(context, _statusLabel(order, businessType), status),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text('₹$total', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
            Text('$payment · $paymentStatus', style: Theme.of(context).textTheme.bodySmall),
          ]),
          if ((order['tableNumber']?.toString().isNotEmpty ?? false)) _infoLine(Icons.table_restaurant_outlined, 'Table ${order['tableNumber']}'),
          if ((order['roomNumber']?.toString().isNotEmpty ?? false)) _infoLine(Icons.hotel_outlined, 'Room ${order['roomNumber']}'),
          if ((order['deliveryAddress']?.toString().isNotEmpty ?? false)) _infoLine(Icons.location_on_outlined, order['deliveryAddress'].toString()),
          if ((order['customerNote']?.toString().isNotEmpty ?? false)) _infoLine(Icons.sticky_note_2_outlined, order['customerNote'].toString()),
          if (order['items'] is List && (order['items'] as List).isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Items', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            ...(order['items'] as List).whereType<Map>().map((item) => Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Expanded(child: Text('${item['itemName'] ?? 'Item'}  × ${item['quantity'] ?? 1}', style: Theme.of(context).textTheme.bodySmall)),
                Text('₹${item['lineTotal'] ?? '0'}', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
              ]),
            )),
          ],
          const SizedBox(height: 13),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => OrderReceiptScreen(order: order, ownerView: true),
              )),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('View bill'),
            ),
            if (id != null && next.isNotEmpty)
              ...next.map((nextStatus) {
                if (nextStatus == 'ACCEPTED') {
                  return FilledButton.icon(
                    onPressed: _updatingOrderIds.contains(id) ? null : () => _changeStatus(id, nextStatus, order, businessType),
                    icon: _updatingOrderIds.contains(id)
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Accept order'),
                  );
                }
                if (nextStatus == 'REJECTED') {
                  return OutlinedButton.icon(
                    onPressed: _updatingOrderIds.contains(id) ? null : () => _changeStatus(id, nextStatus, order, businessType),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                  );
                }
                return FilledButton.tonal(
                  onPressed: _updatingOrderIds.contains(id) ? null : () => _changeStatus(id, nextStatus, order, businessType),
                  child: Text(_updatingOrderIds.contains(id) ? 'Updating…' : _actionLabel(nextStatus, order, businessType)),
                );
              }),
          ]),
          if (isPending)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Accept this order to start the ${businessType == 'FOOD' ? 'preparation' : 'fulfilment'} workflow.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
        ]),
      ),
    );
  }

  Widget _infoLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16),
          const SizedBox(width: 7),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
        ]),
      );

  Widget _statusChip(BuildContext context, String label, String status) {
    final color = status == 'COMPLETED'
        ? const Color(0xFF16835D)
        : status == 'REJECTED' || status == 'CANCELLED'
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.primary;
    return Container(
      constraints: const BoxConstraints(maxWidth: 132),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(40)),
      child: Text(label, textAlign: TextAlign.center,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Order Operations'),
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PaymentSettingsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Payments'),
            ),
            IconButton(onPressed: () => context.push('/business/online-payments'), icon: const Icon(Icons.receipt_long_outlined), tooltip: 'Online payment ledger'),
            IconButton(onPressed: reload, icon: const Icon(Icons.refresh), tooltip: 'Refresh orders'),
          ],
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              final error = snapshot.error;
              final message = error is DioException
                  ? (error.response?.data?.toString() ?? error.message ?? 'Unknown API error')
                  : error.toString();
              return Center(child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  const Text('Unable to load orders', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  SelectableText(message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(onPressed: reload, icon: const Icon(Icons.refresh), label: const Text('Retry')),
                ]),
              ));
            }
            final data = snapshot.data ?? <String, dynamic>{};
            final businessType = (data['businessType']?.toString() ?? 'OTHER').toUpperCase();
            final counts = (data['countsByStatus'] as Map?)?.map((key, value) => MapEntry(key.toString(), value)) ?? <String, dynamic>{};
            final orders = (data['recentOrders'] as List?) ?? const [];
            return RefreshIndicator(
              onRefresh: refreshOrders,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                children: [
                  Text('Your order desk', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(businessType == 'FOOD'
                      ? 'Accept incoming orders, prepare them and mark them served.'
                      : 'Review each order, accept it and keep customers updated.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 16),
                  _buildStatusCards(context, counts, businessType),
                  const SizedBox(height: 23),
                  Text('Recent orders', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 11),
                  if (orders.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 38),
                      child: Column(children: [
                        Icon(Icons.inbox_outlined, size: 52, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        const SizedBox(height: 12),
                        const Text('No orders yet', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        const Text('New customer orders will appear here.'),
                      ]),
                    )
                  else
                    ...orders.whereType<Map>().map((raw) => _buildOrderCard(
                          context,
                          Map<String, dynamic>.from(raw),
                          _businessType(Map<String, dynamic>.from(raw), businessType),
                        )),
                ],
              ),
            );
          },
        ),
      );
}

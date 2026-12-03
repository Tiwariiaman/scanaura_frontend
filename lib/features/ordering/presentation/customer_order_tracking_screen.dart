import 'package:flutter/material.dart';

import '../data/order_models.dart';
import '../data/order_repository.dart';
import 'order_receipt_screen.dart';
import 'customer_online_payment_screen.dart';

class CustomerOrderTrackingScreen extends StatefulWidget {
  const CustomerOrderTrackingScreen({
    super.key,
    required this.repository,
    required this.qrCode,
    this.initialOrderNumber,
    this.initialPhone,
  });

  final OrderRepository repository;
  final String qrCode;
  final String? initialOrderNumber;
  final String? initialPhone;

  @override
  State<CustomerOrderTrackingScreen> createState() =>
      _CustomerOrderTrackingScreenState();
}

class _CustomerOrderTrackingScreenState extends State<CustomerOrderTrackingScreen> {
  final _order = TextEditingController();
  final _phone = TextEditingController();
  PlacedOrder? _result;
  bool _loading = false;
  bool _startingPayment = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _order.text = widget.initialOrderNumber ?? '';
    _phone.text = widget.initialPhone ?? '';
    if (_order.text.isNotEmpty && _phone.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
    }
  }

  @override
  void dispose() {
    _order.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    if (_order.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = 'Enter the last 6 characters of your order ID and phone number.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.repository.lookup(
        orderNumber: _order.text.trim(),
        phone: _phone.text.trim(),
        qrCode: widget.qrCode,
      );
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _statusLabel(String value, Map<String, dynamic> order) {
    final businessType = order['businessType']?.toString().toUpperCase() ?? 'OTHER';
    final fulfilment = order['fulfilmentType']?.toString().toUpperCase() ?? '';
    return switch (value.toUpperCase()) {
      'PENDING' => 'Waiting for business confirmation',
      'ACCEPTED' => 'Order accepted',
      'PREPARING' => 'Preparing your order',
      'READY' => 'Ready for pickup',
      'OUT_FOR_DELIVERY' => 'On the way',
      'COMPLETED' => fulfilment == 'DELIVERY'
          ? 'Delivered successfully'
          : fulfilment == 'PICKUP'
              ? 'Picked up successfully'
              : businessType == 'FOOD' || businessType == 'HOTEL'
                  ? 'Served successfully'
                  : 'Completed successfully',
      'REJECTED' => 'Order rejected by business',
      'CANCELLED' => 'Order cancelled',
      _ => value.replaceAll('_', ' '),
    };
  }

  double _amount(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Track your order'),
          actions: [
            IconButton(
              onPressed: _loading ? null : _lookup,
              tooltip: 'Refresh status',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Order updates', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            Text('Enter the last 6 characters of your order ID and phone number to check the latest status.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 18),
            TextField(
              controller: _order,
              decoration: InputDecoration(labelText: 'Last 6 characters of order ID', prefixIcon: const Icon(Icons.receipt_long_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
            ),
            const SizedBox(height: 11),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: 'Phone number used for order', prefixIcon: const Icon(Icons.phone_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _loading ? null : _lookup,
              icon: _loading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.search_rounded),
              label: Text(_loading ? 'Checking…' : 'Find order'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (_result != null) ...[
              const SizedBox(height: 24),
              _buildOrder(context, _result!),
            ],
          ],
        ),
      );

  bool paidOrder(Map<String, dynamic> order) => (order['paymentStatus']?.toString().toUpperCase() ?? '') == 'PAID';

  Widget _buildOrder(BuildContext context, PlacedOrder result) {
    final order = result.raw;
    final status = result.status.toUpperCase();
    final businessType = order['businessType']?.toString().toUpperCase() ?? 'OTHER';
    final label = _statusLabel(status, order);
    final isDone = status == 'COMPLETED';
    final isRejected = status == 'REJECTED' || status == 'CANCELLED';
    final color = isDone
        ? const Color(0xFF16835D)
        : isRejected
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.primary;
    final items = (order['items'] as List? ?? const []).whereType<Map>().toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Card(
        elevation: 0,
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Order ${result.orderNumber}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
              Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ]),
            const SizedBox(height: 12),
            Text(label, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: color)),
            const SizedBox(height: 5),
            Text(businessType == 'FOOD'
                ? 'Your order is being handled by the food team.'
                : 'The business will update this timeline as your order progresses.'),
            const SizedBox(height: 14),
            Row(children: [
              const Icon(Icons.payments_outlined, size: 18),
              const SizedBox(width: 7),
              Text('Total  ₹${result.grandTotal.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 13),
      FilledButton.tonalIcon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => OrderReceiptScreen(order: order, ownerView: false),
        )),
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('View / download bill'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
      if ((order['paymentMethod']?.toString().toUpperCase() ?? '') == 'ONLINE' && !paidOrder(order)) ...[
        const SizedBox(height: 9),
        FilledButton.icon(
          onPressed: _startingPayment ? null : () async {
            final orderId = order['id']?.toString();
            if (orderId == null || orderId.isEmpty) return;
            setState(() => _startingPayment = true);
            try {
              final payment = await widget.repository.startOnlinePayment(qrCode: widget.qrCode, orderId: orderId, phone: _phone.text.trim());
              if (!mounted) return;
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerOnlinePaymentScreen(
                repository: widget.repository, qrCode: widget.qrCode, orderId: orderId,
                orderNumber: result.orderNumber, phone: _phone.text.trim(), payment: payment)));
              await _lookup();
            } catch (e) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
            } finally { if (mounted) setState(() => _startingPayment = false); }
          },
          icon: _startingPayment ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.payments_outlined),
          label: Text(_startingPayment ? 'Opening payment…' : 'Continue online payment'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
      if (items.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text('Your items', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        ...items.map((item) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${item['itemName'] ?? 'Item'}  × ${item['quantity'] ?? 1}'),
          trailing: Text('₹${_amount(item['lineTotal']).toStringAsFixed(2)}'),
        )),
      ],
      if (order['statusHistory'] is List) ...[
        const SizedBox(height: 14),
        Text('Status timeline', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ...(order['statusHistory'] as List).whereType<Map>().map((event) {
          final eventStatus = event['status']?.toString() ?? '';
          final createdAt = event['createdAt']?.toString() ?? '';
          return ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(Icons.check_circle, color: eventStatus == status ? color : Theme.of(context).colorScheme.outline),
            title: Text(_statusLabel(eventStatus, order), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([
              if (createdAt.isNotEmpty) createdAt.replaceFirst('T', ' ').split('.').first,
              if ((event['note']?.toString().isNotEmpty ?? false)) event['note'].toString(),
            ].join(' · ')),
          );
        }),
      ],
    ]);
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/order_models.dart';
import 'providers/order_cart_provider.dart';
import '../data/order_repository.dart';
import 'customer_order_tracking_screen.dart';
import 'customer_online_payment_screen.dart';
import '../../../core/providers/app_providers.dart';
import '../../public_menu/presentation/providers/public_notifier.dart';

class CustomerCheckoutScreen extends ConsumerStatefulWidget {
  const CustomerCheckoutScreen({
    super.key,
    required this.qrCode,
    required this.lines,
    required this.repository,
  });
  final String qrCode;
  final List<OrderCartLine> lines;
  final OrderRepository repository;
  @override
  ConsumerState<CustomerCheckoutScreen> createState() =>
      _CustomerCheckoutScreenState();
}

class _CustomerCheckoutScreenState
    extends ConsumerState<CustomerCheckoutScreen> {
  final _name = TextEditingController(),
      _phone = TextEditingController(),
      _address = TextEditingController(),
      _table = TextEditingController(),
      _room = TextEditingController(),
      _note = TextEditingController();
  OrderFulfilment _fulfilment = OrderFulfilment.takeaway;
  OrderPaymentMethod _payment = OrderPaymentMethod.payAtCounter;
  bool _busy = false;
  bool _initializedPolicy = false;
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _table.dispose();
    _room.dispose();
    _note.dispose();
    super.dispose();
  }

  double get total => widget.lines.fold(0, (a, b) => a + b.total);

  String get _businessType => (ref.read(publicNotifierProvider).landing?.businessType ?? 'OTHER').toUpperCase();

  List<OrderFulfilment> get _allowedFulfilments {
    final landing = ref.read(publicNotifierProvider).landing;
    switch (_businessType) {
      case 'FOOD':
        return [
          if (landing?.dineInEnabled == true) OrderFulfilment.dineIn,
          if (landing?.takeawayEnabled == true) OrderFulfilment.takeaway,
          if (landing?.deliveryEnabled == true) OrderFulfilment.delivery,
        ];
      case 'RETAIL':
      case 'ECOMMERCE':
      case 'PERSONAL_BRAND':
        return [
          if (landing?.pickupEnabled == true) OrderFulfilment.pickup,
          if (landing?.deliveryEnabled == true) OrderFulfilment.delivery,
        ];
      case 'HOTEL':
        return [
          if (landing?.roomServiceEnabled == true) OrderFulfilment.roomService,
          if (landing?.selfServiceEnabled == true) OrderFulfilment.selfService,
        ];
      default:
        return const [];
    }
  }

  List<OrderPaymentMethod> get _allowedPayments {
    final landing = ref.read(publicNotifierProvider).landing;
    final selectedMode = _fulfilment.apiValue;
    final rows = landing?.paymentOptions ?? const <Map<String, dynamic>>[];
    final values = rows.where((row) =>
      (row['fulfilmentType']?.toString().toUpperCase() == selectedMode) &&
      row['enabled'] == true && row['available'] == true
    ).map((row) => row['paymentMethod']?.toString().toUpperCase());
    return values.map((value) {
      for (final method in OrderPaymentMethod.values) {
        if (method.apiValue == value) return method;
      }
      return null;
    }).whereType<OrderPaymentMethod>().toList(growable: false);
  }

  void _changeFulfilment(OrderFulfilment value) {
    setState(() {
      _fulfilment = value;
      final methods = _allowedPayments;
      _payment = methods.contains(OrderPaymentMethod.payAtCounter)
          ? OrderPaymentMethod.payAtCounter
          : methods.contains(OrderPaymentMethod.cashOnDelivery)
              ? OrderPaymentMethod.cashOnDelivery
              : methods.isNotEmpty ? methods.first : OrderPaymentMethod.payAtCounter;
    });
  }
  Future<void> _submit() async {
    if (widget.lines.isEmpty ||
        _name.text.trim().isEmpty ||
        _phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your name and phone number')),
      );
      return;
    }
    if (_fulfilment == OrderFulfilment.delivery &&
            _address.text.trim().isEmpty ||
        _fulfilment == OrderFulfilment.dineIn && _table.text.trim().isEmpty ||
        _fulfilment == OrderFulfilment.roomService &&
            _room.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complete the fulfilment details')),
      );
      return;
    }
    if (!_allowedFulfilments.contains(_fulfilment)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This fulfilment option is not available for this business.')));
      return;
    }
    if (!_allowedPayments.contains(_payment)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This payment method is not enabled. Select another method or contact the business.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await widget.repository.place(
        qrCode: widget.qrCode,
        customerName: _name.text.trim(),
        phone: _phone.text.trim(),
        fulfilment: _fulfilment,
        payment: _payment,
        items: widget.lines,
        tableNumber: _table.text.trim().isEmpty ? null : _table.text.trim(),
        roomNumber: _room.text.trim().isEmpty ? null : _room.text.trim(),
        address: _address.text.trim().isEmpty ? null : _address.text.trim(),
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      if (mounted) {
        if (_payment == OrderPaymentMethod.online) {
          final orderId = result.raw['id']?.toString();
          if (orderId == null || orderId.isEmpty) throw Exception('Order was created, but its reference is missing. Contact the business before placing another order.');
          try {
            final payment = await widget.repository.startOnlinePayment(qrCode: widget.qrCode, orderId: orderId, phone: _phone.text.trim());
            if (!mounted) return;
            ref.read(orderCartProvider.notifier).clear();
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerOnlinePaymentScreen(
              repository: widget.repository, qrCode: widget.qrCode, orderId: orderId,
              orderNumber: result.orderNumber, phone: _phone.text.trim(), payment: payment)));
            return;
          } catch (paymentError) {
            if (!mounted) return;
            ref.read(orderCartProvider.notifier).clear();
            await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
              title: const Text('Order received; payment not started'),
              content: Text('Your order ${result.orderNumber} has been created, but the payment session could not be started. Do not place the order again. Please contact the business.\n\n${paymentError.toString()}'),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
            ));
            return;
          }
        }
        ref.read(orderCartProvider.notifier).clear();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            title: const Text('Order placed'),
            content: Text(
              'Order ${result.orderNumber} received. Total ₹${result.grandTotal.toStringAsFixed(2)}',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => CustomerOrderTrackingScreen(
                      repository: widget.repository,
                      qrCode: widget.qrCode,
                      initialOrderNumber: result.orderNumber,
                      initialPhone: _phone.text.trim(),
                    ),
                  ));
                },
                child: const Text('Track order'),
              ),
              FilledButton(
                onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_initializedPolicy) {
      final modes = _allowedFulfilments;
      if (modes.isNotEmpty && !modes.contains(_fulfilment)) _fulfilment = modes.first;
      final methods = _allowedPayments;
      if (methods.isNotEmpty && !methods.contains(_payment)) _payment = methods.first;
      _initializedPolicy = true;
    }
    return Scaffold(
    appBar: AppBar(title: const Text('Checkout')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Order summary', style: Theme.of(context).textTheme.titleLarge),
        ...widget.lines.map(
          (l) => ListTile(
            title: Text(l.name),
            subtitle: Text(
              '${l.quantity} × ₹${l.unitPrice.toStringAsFixed(2)}',
            ),
            trailing: Text('₹${l.total.toStringAsFixed(2)}'),
          ),
        ),
        ListTile(
          title: const Text('Total'),
          trailing: Text(
            '₹${total.toStringAsFixed(2)}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const Divider(),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Your name'),
        ),
        TextField(
          controller: _phone,
          decoration: const InputDecoration(labelText: 'Phone number'),
          keyboardType: TextInputType.phone,
        ),
        DropdownButtonFormField<OrderFulfilment>(
          value: _allowedFulfilments.contains(_fulfilment) ? _fulfilment : (_allowedFulfilments.isNotEmpty ? _allowedFulfilments.first : null),
          decoration: const InputDecoration(labelText: 'Fulfilment'),
          items: _allowedFulfilments.map((v) => DropdownMenuItem(value: v, child: Text(v.label))).toList(),
          onChanged: _allowedFulfilments.isEmpty ? null : (v) { if (v != null) _changeFulfilment(v); },
        ),
        if (_fulfilment == OrderFulfilment.delivery)
          TextField(
            controller: _address,
            decoration: const InputDecoration(labelText: 'Delivery address'),
            maxLines: 2,
          ),
        if (_fulfilment == OrderFulfilment.dineIn)
          TextField(
            controller: _table,
            decoration: const InputDecoration(labelText: 'Table number'),
          ),
        if (_fulfilment == OrderFulfilment.roomService)
          TextField(
            controller: _room,
            decoration: const InputDecoration(labelText: 'Room number'),
          ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
            labelText: 'Order instructions (optional)',
          ),
        ),
        DropdownButtonFormField<OrderPaymentMethod>(
          value: _allowedPayments.contains(_payment) ? _payment : (_allowedPayments.isNotEmpty ? _allowedPayments.first : null),
          decoration: const InputDecoration(labelText: 'Payment method'),
          items: _allowedPayments.map((v) => DropdownMenuItem(value: v, child: Text(v.label))).toList(),
          onChanged: _allowedPayments.isEmpty ? null : (v) => setState(() => _payment = v ?? _payment),
        ),
        if (_allowedPayments.isEmpty)
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('No active payment method is available for this fulfilment. Please contact the business.')),

        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy || _allowedFulfilments.isEmpty || _allowedPayments.isEmpty ? null : _submit,
          child: _busy
              ? const CircularProgressIndicator()
              : const Text('Place order'),
        ),
      ],
    ),
  );
  }
}

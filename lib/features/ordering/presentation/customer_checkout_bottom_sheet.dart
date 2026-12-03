import 'package:flutter/material.dart';

import '../../public_menu/data/models/landing_response.dart';
import '../data/order_models.dart';
import '../data/order_repository.dart';

class CustomerCheckoutBottomSheet extends StatefulWidget {
  const CustomerCheckoutBottomSheet({
    super.key,
    required this.qrCode,
    required this.repository,
    required this.lines,
    required this.landing,
  });

  final String qrCode;
  final OrderRepository repository;
  final List<OrderCartLine> lines;
  final LandingResponse landing;

  @override
  State<CustomerCheckoutBottomSheet> createState() =>
      _CustomerCheckoutBottomSheetState();
}

class _CustomerCheckoutBottomSheetState
    extends State<CustomerCheckoutBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _table = TextEditingController();
  final _room = TextEditingController();
  final _note = TextEditingController();
  OrderFulfilment? _fulfilment;
  OrderPaymentMethod? _payment;
  bool _submitting = false;
  late List<OrderCartLine> _lines;

  String get _type => widget.landing.businessType.toUpperCase();
  bool get _food => _type == 'FOOD';
  bool get _hotel => _type == 'HOTEL';
  bool get _delivery => _fulfilment == OrderFulfilment.delivery;

  double get _subtotal => _lines.fold(0, (sum, line) => sum + line.total);

  List<OrderFulfilment> get _fulfilments {
    final landing = widget.landing;
    switch (_type) {
      case 'FOOD':
        return [
          if (landing.dineInEnabled) OrderFulfilment.dineIn,
          if (landing.takeawayEnabled) OrderFulfilment.takeaway,
          if (landing.deliveryEnabled) OrderFulfilment.delivery,
        ];
      case 'RETAIL':
      case 'ECOMMERCE':
      case 'PERSONAL_BRAND':
        return [
          if (landing.pickupEnabled) OrderFulfilment.pickup,
          if (landing.deliveryEnabled) OrderFulfilment.delivery,
        ];
      case 'HOTEL':
        return [
          if (landing.roomServiceEnabled) OrderFulfilment.roomService,
          if (landing.selfServiceEnabled) OrderFulfilment.selfService,
        ];
      default:
        return const [];
    }
  }

  List<OrderPaymentMethod> get _payments {
    final mode = _fulfilment?.apiValue;
    if (mode == null) return const [];
    final result = <OrderPaymentMethod>[];
    for (final row in widget.landing.paymentOptions) {
      if (row['fulfilmentType']?.toString().toUpperCase() != mode ||
          row['enabled'] != true || row['available'] != true) {
        continue;
      }
      final value = row['paymentMethod']?.toString().toUpperCase();
      for (final method in OrderPaymentMethod.values) {
        if (method.apiValue == value && !result.contains(method)) {
          result.add(method);
        }
      }
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _lines = List<OrderCartLine>.from(widget.lines);
    final modes = _fulfilments;
    if (modes.isNotEmpty) _fulfilment = modes.first;
    _resetPayment();
  }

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

  void _adjustLine(OrderCartLine line, int delta) {
    final index = _lines.indexWhere((value) => value.id == line.id);
    if (index < 0) return;
    final current = _lines[index];
    final quantity = current.quantity + delta;
    setState(() {
      if (quantity <= 0) {
        _lines.removeAt(index);
      } else {
        _lines[index] = OrderCartLine(
          id: current.id,
          name: current.name,
          unitPrice: current.unitPrice,
          quantity: quantity,
          catalogId: current.catalogId,
          serviceId: current.serviceId,
          packageId: current.packageId,
          note: current.note,
          variantId: current.variantId,
          variantName: current.variantName,
        );
      }
    });
  }

  void _resetPayment() {
    final methods = _payments;
    if (methods.isEmpty) {
      _payment = null;
    } else if (methods.contains(OrderPaymentMethod.payAtCounter)) {
      _payment = OrderPaymentMethod.payAtCounter;
    } else if (methods.contains(OrderPaymentMethod.cashOnDelivery)) {
      _payment = OrderPaymentMethod.cashOnDelivery;
    } else {
      _payment = methods.first;
    }
  }

  void _selectFulfilment(OrderFulfilment value) {
    setState(() {
      _fulfilment = value;
      _resetPayment();
    });
  }

  String get _fulfilmentHelper => switch (_fulfilment) {
        OrderFulfilment.dineIn => 'We will prepare this order for your table.',
        OrderFulfilment.takeaway => 'Collect your order from the counter.',
        OrderFulfilment.delivery => 'We will deliver to the address you provide.',
        OrderFulfilment.roomService => 'Your order will be sent to your hotel room.',
        OrderFulfilment.selfService => 'Place your order for collection at the hotel outlet.',
        OrderFulfilment.pickup => 'Collect your order from the business.',
        null => 'Choose how you would like to receive your order.',
      };

  Future<void> _placeOrder() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final fulfilment = _fulfilment;
    final payment = _payment;
    if (fulfilment == null || payment == null) {
      _message('This business has no active fulfilment or payment option for your selection.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final order = await widget.repository.place(
        qrCode: widget.qrCode,
        customerName: _name.text.trim(),
        phone: _phone.text.trim(),
        fulfilment: fulfilment,
        payment: payment,
        items: List<OrderCartLine>.from(_lines),
        tableNumber: _table.text.trim().isEmpty ? null : _table.text.trim(),
        roomNumber: _room.text.trim().isEmpty ? null : _room.text.trim(),
        address: _address.text.trim().isEmpty ? null : _address.text.trim(),
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(order);
    } catch (error) {
      _message(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(value),
    ));
  }

  InputDecoration _field(String label, IconData icon, {String? hint}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: media.size.height * .94,
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 42, height: 4,
              decoration: BoxDecoration(color: theme.colorScheme.outlineVariant, borderRadius: BorderRadius.circular(8))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Checkout', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(widget.landing.businessName, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ])),
              IconButton(onPressed: _submitting ? null : () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          const Divider(height: 1),
          Expanded(child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              children: [
                _sectionTitle(context, 'Your order', 'Review items before placing your order'),
                Card(
                  elevation: 0,
                  color: theme.colorScheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      ..._lines.map((line) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(line.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                            Text('₹${line.unitPrice.toStringAsFixed(2)} each', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                          ])),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: _submitting ? null : () => _adjustLine(line, -1),
                            icon: const Icon(Icons.remove_circle_outline_rounded, size: 19),
                          ),
                          Text('${line.quantity}', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: _submitting ? null : () => _adjustLine(line, 1),
                            icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                          ),
                          const SizedBox(width: 4),
                          Text('₹${line.total.toStringAsFixed(2)}', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
                        ]),
                      )),
                      const Divider(height: 18),
                      Row(children: [
                        Expanded(child: Text('Order total', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                        Text('₹${_subtotal.toStringAsFixed(2)}', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(height: 22),
                _sectionTitle(context, 'Contact details', 'So the business can confirm your order'),
                TextFormField(controller: _name, textCapitalization: TextCapitalization.words,
                    decoration: _field('Your name', Icons.person_outline),
                    validator: (v) => (v?.trim().isEmpty ?? true) ? 'Enter your name' : null),
                const SizedBox(height: 11),
                TextFormField(controller: _phone, keyboardType: TextInputType.phone,
                    decoration: _field('Mobile number', Icons.phone_outlined, hint: 'Used for order updates'),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return 'Enter your mobile number';
                      if (value.replaceAll(RegExp(r'\D'), '').length < 10) return 'Enter a valid mobile number';
                      return null;
                    }),
                const SizedBox(height: 22),
                _sectionTitle(context, 'How would you like to receive it?', _fulfilmentHelper),
                if (_fulfilments.isEmpty)
                  const Text('Ordering is not currently enabled for this business type.')
                else Wrap(spacing: 9, runSpacing: 9, children: _fulfilments.map((mode) => ChoiceChip(
                  selected: mode == _fulfilment,
                  avatar: Icon(_fulfilmentIcon(mode), size: 17),
                  label: Text(mode.label),
                  onSelected: (_) => _selectFulfilment(mode),
                )).toList()),
                if (_fulfilment == OrderFulfilment.delivery) ...[
                  const SizedBox(height: 12),
                  TextFormField(controller: _address, maxLines: 3, textCapitalization: TextCapitalization.sentences,
                      decoration: _field('Delivery address', Icons.location_on_outlined, hint: 'House / shop, street, area, landmark'),
                      validator: (v) => _delivery && (v?.trim().isEmpty ?? true) ? 'Enter your delivery address' : null),
                ],
                if (_fulfilment == OrderFulfilment.dineIn) ...[
                  const SizedBox(height: 12),
                  TextFormField(controller: _table, decoration: _field('Table number', Icons.table_restaurant_outlined),
                      validator: (v) => _fulfilment == OrderFulfilment.dineIn && (v?.trim().isEmpty ?? true) ? 'Enter your table number' : null),
                ],
                if (_fulfilment == OrderFulfilment.roomService) ...[
                  const SizedBox(height: 12),
                  TextFormField(controller: _room, decoration: _field('Room number', Icons.hotel_outlined),
                      validator: (v) => _fulfilment == OrderFulfilment.roomService && (v?.trim().isEmpty ?? true) ? 'Enter your room number' : null),
                ],
                const SizedBox(height: 22),
                _sectionTitle(context, 'Payment method', 'Choose an option enabled by this business'),
                if (_payments.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(14)),
                    child: const Text('No payment option is active for this fulfilment. Please contact the business.'),
                  )
                else ..._payments.map((method) => RadioListTile<OrderPaymentMethod>(
                  value: method,
                  groupValue: _payment,
                  onChanged: (value) => setState(() => _payment = value),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(method.label),
                  secondary: Icon(_paymentIcon(method)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                )),
                const SizedBox(height: 12),
                _sectionTitle(context, 'Anything else?', 'Optional instructions for the business'),
                TextFormField(controller: _note, maxLines: 2, textCapitalization: TextCapitalization.sentences,
                    decoration: _field('Order note (optional)', Icons.edit_note_rounded, hint: 'Preferences, directions or special requests')),
                const SizedBox(height: 20),
                Text(
                  _hotel ? 'Room service orders are sent to the hotel team.' : _food ? 'The kitchen will confirm your order before preparing it.' : 'The business will confirm your order before fulfilment.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          )),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              decoration: BoxDecoration(color: theme.colorScheme.surface, boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: .07), blurRadius: 18, offset: const Offset(0, -5)),
              ]),
              child: Row(children: [
                Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Total', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  Text('₹${_subtotal.toStringAsFixed(2)}', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                ])),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: FilledButton.icon(
                  onPressed: _submitting || _lines.isEmpty || _fulfilment == null || _payment == null ? null : _placeOrder,
                  icon: _submitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.lock_outline_rounded),
                  label: Text(_submitting ? 'Placing order…' : 'Place order'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                )),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
      );

  IconData _fulfilmentIcon(OrderFulfilment mode) => switch (mode) {
        OrderFulfilment.dineIn => Icons.table_restaurant_outlined,
        OrderFulfilment.takeaway => Icons.shopping_bag_outlined,
        OrderFulfilment.delivery => Icons.delivery_dining_outlined,
        OrderFulfilment.roomService => Icons.room_service_outlined,
        OrderFulfilment.selfService => Icons.storefront_outlined,
        OrderFulfilment.pickup => Icons.store_mall_directory_outlined,
      };

  IconData _paymentIcon(OrderPaymentMethod method) => switch (method) {
        OrderPaymentMethod.cashOnDelivery => Icons.payments_outlined,
        OrderPaymentMethod.payAtCounter => Icons.point_of_sale_outlined,
        OrderPaymentMethod.payAtPickup => Icons.storefront_outlined,
        OrderPaymentMethod.payAtReception => Icons.hotel_outlined,
        OrderPaymentMethod.online => Icons.credit_card_outlined,
      };
}

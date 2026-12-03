import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/order_receipt_file_service.dart';
import '../data/order_receipt_pdf_builder.dart';

class OrderReceiptScreen extends StatefulWidget {
  const OrderReceiptScreen({
    super.key,
    required this.order,
    this.ownerView = false,
    this.onTrack,
  });

  final Map<String, dynamic> order;
  final bool ownerView;
  final VoidCallback? onTrack;

  @override
  State<OrderReceiptScreen> createState() => _OrderReceiptScreenState();
}

class _OrderReceiptScreenState extends State<OrderReceiptScreen> {
  bool _busy = false;

  Map<String, dynamic> get _order => widget.order;
  String _value(String key, [String fallback = '']) =>
      _order[key]?.toString().trim().isNotEmpty == true
          ? _order[key].toString().trim()
          : fallback;
  double _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;
  String _money(dynamic value) => '₹${_number(value).toStringAsFixed(2)}';
  String _pretty(String value) => value
      .toLowerCase()
      .split('_')
      .map((part) => part.isEmpty
          ? part
          : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');

  String get _businessType => _value('businessType', 'OTHER').toUpperCase();
  String get _fulfilment => _value('fulfilmentType').toUpperCase();
  String get _statusLabel {
    final status = _value('status', 'PENDING').toUpperCase();
    if (status == 'COMPLETED') {
      if (_businessType == 'FOOD' && _fulfilment != 'DELIVERY') {
        return 'Served successfully';
      }
      if (_fulfilment == 'PICKUP') return 'Picked up';
      if (_fulfilment == 'DELIVERY') return 'Delivered';
      return 'Completed';
    }
    return switch (status) {
      'PENDING' => 'Waiting for business confirmation',
      'ACCEPTED' => 'Accepted',
      'PREPARING' => 'Preparing your order',
      'READY' => 'Ready for pickup',
      'OUT_FOR_DELIVERY' => 'On the way',
      'REJECTED' => 'Rejected',
      'CANCELLED' => 'Cancelled',
      _ => _pretty(status),
    };
  }

  String get _fileName {
    final safe = _value('orderNumber', 'order-receipt')
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-');
    return 'ScanAura-$safe.pdf';
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await downloadOrderReceipt(
        OrderReceiptPdfBuilder.build(_order),
        _fileName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(widget.ownerView
            ? 'Receipt saved: $path'
            : 'Your receipt is ready: $path'),
        behavior: SnackBarBehavior.floating,
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not download receipt: $error'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = OrderReceiptPdfBuilder.build(_order);
      await SharePlus.instance.share(ShareParams(
        title: 'Receipt ${_value('orderNumber')}',
        text: 'Receipt from ${_value('businessName', 'ScanAura business')} · '
            'Total ${_money(_order['grandTotal'])}',
        files: [XFile.fromData(
          bytes,
          name: _fileName,
          mimeType: 'application/pdf',
        )],
      ));
    } catch (error) {
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(
        text: 'Receipt ${_value('orderNumber')}\n'
            '${_value('businessName')}\n'
            'Total: ${_money(_order['grandTotal'])}',
      ));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Sharing is unavailable. Receipt details copied. ($error)'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = (_order['items'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final address = [
      _value('businessAddress'),
      _value('businessCity'),
      _value('businessState'),
      _value('businessPincode'),
    ].where((part) => part.isNotEmpty).join(', ');
    final status = _value('status', 'PENDING').toUpperCase();
    final statusColor = status == 'REJECTED' || status == 'CANCELLED'
        ? theme.colorScheme.error
        : status == 'COMPLETED'
            ? const Color(0xFF16835D)
            : theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order receipt'),
        actions: [
          IconButton(
            tooltip: 'Share receipt',
            onPressed: _busy ? null : _share,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF123B36),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.receipt_long_rounded, color: Colors.white),
                  const SizedBox(width: 9),
                  Text('SCAN AURA  •  RECEIPT',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white70,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                      )),
                ]),
                const SizedBox(height: 18),
                Text(_value('businessName', 'Business'),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    )),
                if (address.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(address, style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70)),
                ],
                const SizedBox(height: 22),
                Text('TOTAL PAID / DUE',
                    style: theme.textTheme.labelMedium?.copyWith(color: Colors.white70, letterSpacing: 1)),
                const SizedBox(height: 3),
                Text(_money(_order['grandTotal']),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    )),
                const SizedBox(height: 14),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _darkTag('Order ${_value('orderNumber', '—')}'),
                  _darkTag(_pretty(_fulfilment)),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.circle, size: 9, color: statusColor),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_statusLabel,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                ]),
                const SizedBox(height: 8),
                Text('Payment: ${_pretty(_value('paymentMethod', '—'))} · ${_pretty(_value('paymentStatus', 'PENDING'))}',
                    style: theme.textTheme.bodySmall),
                Text('Placed: ${_value('createdAt', 'Date unavailable').replaceFirst('T', ' ').split('.').first}',
                    style: theme.textTheme.bodySmall),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          _sectionCard(context, 'Customer', [
            _detailLine(Icons.person_outline, _value('customerName', 'Customer')),
            _detailLine(Icons.phone_outlined, _value('customerPhone', '—')),
            if (_value('deliveryAddress').isNotEmpty)
              _detailLine(Icons.location_on_outlined, _value('deliveryAddress')),
            if (_value('tableNumber').isNotEmpty)
              _detailLine(Icons.table_restaurant_outlined, 'Table ${_value('tableNumber')}'),
            if (_value('roomNumber').isNotEmpty)
              _detailLine(Icons.hotel_outlined, 'Room ${_value('roomNumber')}'),
          ]),
          const SizedBox(height: 14),
          _sectionCard(context, 'Order items', [
            if (items.isEmpty) const Text('Item details are not available.'),
            ...items.map((item) {
              final name = item['itemName']?.toString() ?? 'Item';
              final quantity = item['quantity'] ?? 1;
              final note = item['note']?.toString() ?? '';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$name  ×  $quantity', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (note.isNotEmpty) Text(note, style: theme.textTheme.bodySmall),
                    Text('${_money(item['unitPrice'])} each', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ])),
                  Text(_money(item['lineTotal']), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                ]),
              );
            }),
            const Divider(height: 18),
            _amountLine('Subtotal', _money(_order['subtotal'])),
            if (_number(_order['additionalCharges']) > 0)
              _amountLine('Additional charges', _money(_order['additionalCharges'])),
            const SizedBox(height: 8),
            _amountLine('Grand total', _money(_order['grandTotal']), strong: true),
          ]),
          if (_value('customerNote').isNotEmpty) ...[
            const SizedBox(height: 14),
            _sectionCard(context, 'Special instructions', [Text(_value('customerNote'))]),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _busy ? null : _download,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.download_rounded),
            label: Text(_busy ? 'Preparing receipt…' : 'Download PDF receipt'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: _busy ? null : _share,
            icon: const Icon(Icons.share_outlined),
            label: const Text('Share receipt'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          ),
          if (widget.onTrack != null) ...[
            const SizedBox(height: 9),
            TextButton.icon(
              onPressed: widget.onTrack,
              icon: const Icon(Icons.local_shipping_outlined),
              label: const Text('Track order updates'),
            ),
          ],
          const SizedBox(height: 12),
          Center(child: Text('Thank you for choosing ${_value('businessName', 'this business')}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
          const SizedBox(height: 4),
          Center(child: Text('Powered by ScanAura', style: theme.textTheme.labelSmall)),
        ],
      ),
    );
  }

  Widget _darkTag(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(30)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      );

  Widget _sectionCard(BuildContext context, String title, List<Widget> children) =>
      Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: .45))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      );

  Widget _detailLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Icon(icon, size: 18), const SizedBox(width: 10), Expanded(child: Text(text))]),
      );

  Widget _amountLine(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontWeight: strong ? FontWeight.w800 : FontWeight.normal))),
          Text(value, style: TextStyle(fontWeight: strong ? FontWeight.w900 : FontWeight.w600, fontSize: strong ? 17 : 14)),
        ]),
      );
}

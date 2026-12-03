import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/order_repository.dart';

class CustomerOnlinePaymentScreen extends StatefulWidget {
  const CustomerOnlinePaymentScreen({super.key, required this.repository, required this.qrCode,
    required this.orderId, required this.orderNumber, required this.phone,
    required this.payment});
  final OrderRepository repository;
  final String qrCode, orderId, orderNumber, phone;
  final Map<String, dynamic> payment;
  @override State<CustomerOnlinePaymentScreen> createState() => _CustomerOnlinePaymentScreenState();
}

class _CustomerOnlinePaymentScreenState extends State<CustomerOnlinePaymentScreen> {
  late Map<String, dynamic> payment;
  bool loading = false, launching = false;
  String? error;
  @override void initState() { super.initState(); payment = widget.payment; }

  String get status => (payment['status'] ?? 'INITIATED').toString().toUpperCase();
  String get paymentStatus => (payment['orderPaymentStatus'] ?? 'INITIATED').toString().toUpperCase();
  double get amount => (payment['amount'] as num?)?.toDouble() ?? double.tryParse('${payment['amount']}') ?? 0;

  Future<void> _refresh() async {
    setState(() { loading = true; error = null; });
    try { final latest = await widget.repository.onlinePaymentStatus(qrCode: widget.qrCode, orderId: widget.orderId, phone: widget.phone);
      if (mounted) setState(() { payment = latest; loading = false; });
    } catch (e) { if (mounted) setState(() { error = e.toString(); loading = false; }); }
  }
  Future<void> _openCheckout() async {
    final value = payment['checkoutUrl']?.toString() ?? '';
    final uri = Uri.tryParse(value);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      setState(() => error = 'The payment gateway returned an invalid checkout link.'); return;
    }
    setState(() => launching = true);
    try { final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) setState(() => error = 'Could not open the payment page. Please try again.');
    } catch (e) { if (mounted) setState(() => error = 'Unable to open payment page: $e'); }
    finally { if (mounted) setState(() => launching = false); }
  }

  @override Widget build(BuildContext context) {
    final verified = paymentStatus == 'PAID' || status == 'VERIFIED_BY_MERCHANT';
    final waiting = status == 'PENDING_VERIFICATION' || status == 'OBSERVED_NOT_SETTLED';
    final failed = const {'FAILED','EXPIRED','CANCELLED'}.contains(status);
    final color = verified ? Colors.green : failed ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary;
    return Scaffold(appBar: AppBar(title: const Text('Online payment'), actions: [IconButton(onPressed: loading ? null : _refresh, icon: const Icon(Icons.refresh), tooltip: 'Refresh payment status')]),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(22)), child: Column(children: [
          Icon(verified ? Icons.verified_rounded : waiting ? Icons.hourglass_top_rounded : failed ? Icons.error_outline_rounded : Icons.lock_outline_rounded, size: 48, color: color),
          const SizedBox(height: 12), Text(verified ? 'Payment verified' : waiting ? 'Payment submitted for verification' : failed ? 'Payment attempt ended' : 'Complete your payment', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900), textAlign: TextAlign.center),
          const SizedBox(height: 6), Text('Order ${widget.orderNumber}', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12), Text('₹${amount.toStringAsFixed(2)}', style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
        ])),
        const SizedBox(height: 18),
        Card(elevation: 0, child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Payment status', style: TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 10),
          _row('Gateway status', status.replaceAll('_', ' ')), _row('Order payment', paymentStatus),
          if ((payment['utr']?.toString().isNotEmpty ?? false)) _row('UPI reference', payment['utr'].toString()),
          const SizedBox(height: 8),
          const Text('Safety note: a UPI reference or bank alert is not proof of settlement. The business verifies the credit against its bank account before marking the order paid.', style: TextStyle(fontSize: 12, height: 1.4)),
        ]))),
        if (!verified && !waiting && !failed) ...[
          const SizedBox(height: 12), FilledButton.icon(onPressed: launching ? null : _openCheckout, icon: launching ? const SizedBox(width: 18,height:18,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.open_in_new), label: Text(launching ? 'Opening…' : 'Continue to secure UPI checkout'), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52))),
        ],
        if (waiting) const Padding(padding: EdgeInsets.only(top: 14), child: Text('Your payment details have been received. The business will verify the amount in its bank account. Do not pay again unless the business confirms the first attempt was not received.', textAlign: TextAlign.center)),
        if (verified) const Padding(padding: EdgeInsets.only(top: 14), child: Text('Your payment has been confirmed by the business.', textAlign: TextAlign.center)),
        if (failed) const Padding(padding: EdgeInsets.only(top: 14), child: Text('This payment attempt did not complete. Contact the business before starting another payment to avoid a duplicate transfer.', textAlign: TextAlign.center)),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 16), OutlinedButton.icon(onPressed: loading ? null : _refresh, icon: loading ? const SizedBox(width: 16,height:16,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.sync), label: const Text('Check payment status')),
      ]));
  }
  Widget _row(String label, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Expanded(child: Text(label, style: const TextStyle(color: Colors.black54))), Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700)))]));
}

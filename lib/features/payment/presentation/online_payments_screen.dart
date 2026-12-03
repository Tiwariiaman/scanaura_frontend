import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';

class OnlinePaymentsScreen extends ConsumerStatefulWidget {
  const OnlinePaymentsScreen({super.key});

  @override
  ConsumerState<OnlinePaymentsScreen> createState() => _OnlinePaymentsScreenState();
}

class _OnlinePaymentsScreenState extends ConsumerState<OnlinePaymentsScreen> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;
  String filter = 'ALL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Map<String, Map<String, dynamic>> get _latestByOrder {
    final latest = <String, Map<String, dynamic>>{};
    for (final payment in rows) {
      final orderId = payment['orderId']?.toString();
      if (orderId != null && orderId.isNotEmpty) {
        latest.putIfAbsent(orderId, () => payment);
      }
    }
    return latest;
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await ref.read(apiClientProvider).get('/api/v1/business/online-payments');
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! List) {
        throw Exception(body is Map ? body['message'] ?? 'Invalid payment response.' : 'Invalid payment response.');
      }
      if (!mounted) return;
      setState(() {
        rows = data.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      });
    } on DioException catch (exception) {
      if (mounted) setState(() => error = _message(exception));
    } catch (exception) {
      if (mounted) setState(() => error = exception.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String _message(DioException exception) {
    final body = exception.response?.data;
    if (body is Map && (body['message'] ?? body['error']) != null) {
      return (body['message'] ?? body['error']).toString();
    }
    final status = exception.response?.statusCode;
    if (status == 400) return 'The payment request is invalid. Refresh and try again.';
    if (status == 401) return 'Your session expired. Please sign in again.';
    if (status == 403) return 'Your account is not allowed to view payment records.';
    if (status == 404) return 'The online payment ledger endpoint is unavailable. Update the backend first.';
    if (status == 409) return 'A payment record changed. Refresh and try again.';
    if (status == 429) return 'Too many requests. Please wait and retry.';
    if (status != null && status >= 500) return 'ScanAura is temporarily unavailable. Please try again.';
    return status == null ? 'Network error. Check your connection.' : 'Unable to load payments (HTTP $status).';
  }

  double _amount(dynamic value) => value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
  String _status(Map<String, dynamic> payment) => (payment['status'] ?? 'INITIATED').toString().toUpperCase();

  bool _isWaiting(Map<String, dynamic> payment) => const {
        'INITIATED', 'ACTIVE', 'QUEUED', 'PROCESSING', 'PENDING_VERIFICATION', 'OBSERVED_NOT_SETTLED', 'MANUAL_REVIEW'
      }.contains(_status(payment));

  bool _isPaid(Map<String, dynamic> payment) => (payment['orderPaymentStatus'] ?? '').toString().toUpperCase() == 'PAID';

  List<Map<String, dynamic>> get filtered => rows.where((payment) {
        final status = _status(payment);
        if (filter == 'PENDING') return !_isPaid(payment) && _isWaiting(payment);
        if (filter == 'PAID') return _isPaid(payment);
        if (filter == 'FAILED') return const {'FAILED', 'EXPIRED', 'CANCELLED'}.contains(status);
        return true;
      }).toList();

  Future<void> _verify(Map<String, dynamic> payment) async {
    final id = payment['id']?.toString();
    if (id == null || id.isEmpty) return;
    final note = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm bank credit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Order ${payment['orderNumber'] ?? ''} · ₹${_amount(payment['amount']).toStringAsFixed(2)}'),
            const SizedBox(height: 10),
            const Text('Only confirm after checking the actual credit in this business\'s receiving bank account. A UTR or gateway notification alone is not proof of settlement.'),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Bank verification note',
                hintText: 'Credit date, amount and bank reference…',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, note.text.trim().isNotEmpty), child: const Text('Confirm paid')),
        ],
      ),
    );
    final verificationNote = note.text.trim();
    note.dispose();
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(apiClientProvider).post(
        '/api/v1/business/online-payments/$id/verify',
        data: {'bankVerificationNote': verificationNote},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment verified. Order marked paid.')));
      await _load();
    } on DioException catch (exception) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(exception))));
    } catch (exception) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Verification failed: $exception')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = filtered;
    final latest = _latestByOrder.values.toList();
    final total = latest.fold<double>(0, (sum, item) => sum + _amount(item['amount']));
    final paid = latest.where(_isPaid).fold<double>(0, (sum, item) => sum + _amount(item['amount']));
    final waiting = latest.where((item) => !_isPaid(item) && _isWaiting(item)).fold<double>(0, (sum, item) => sum + _amount(item['amount']));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Online payments'),
        actions: [IconButton(onPressed: loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh payments')],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 48),
                        const SizedBox(height: 12),
                        Text(error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('Payment overview', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _metric('Order value', total, Icons.account_balance_wallet_outlined)),
                          const SizedBox(width: 8),
                          Expanded(child: _metric('Verified', paid, Icons.verified_outlined)),
                          const SizedBox(width: 8),
                          Expanded(child: _metric('Awaiting', waiting, Icons.hourglass_bottom)),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        children: [
                          _filterChip('ALL', 'All'),
                          _filterChip('PENDING', 'Awaiting verification'),
                          _filterChip('PAID', 'Paid'),
                          _filterChip('FAILED', 'Failed'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (visible.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Column(
                            children: [
                              Icon(Icons.receipt_long_outlined, size: 48),
                              SizedBox(height: 10),
                              Text('No online payments in this view', style: TextStyle(fontWeight: FontWeight.w800)),
                            ],
                          ),
                        )
                      else
                        ...visible.map(_paymentCard),
                    ],
                  ),
                ),
    );
  }

  Widget _filterChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: filter == value,
        onSelected: (_) => setState(() => filter = value),
      );

  Widget _metric(String title, double value, IconData icon) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 19),
            const SizedBox(height: 8),
            Text('₹${value.toStringAsFixed(0)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
            Text(title, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );

  Widget _paymentCard(Map<String, dynamic> payment) {
    final status = _status(payment);
    final paid = _isPaid(payment);
    final reviewable = !paid && const {'PENDING_VERIFICATION', 'OBSERVED_NOT_SETTLED'}.contains(status);
    final color = paid
        ? Colors.green
        : reviewable
            ? Colors.orange
            : Theme.of(context).colorScheme.primary;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Order ${payment['orderNumber'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w900))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(30)),
                  child: Text(paid ? 'PAID' : status.replaceAll('_', ' '), style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text('${payment['customerName'] ?? 'Customer'} · ${payment['customerPhone'] ?? ''}', style: Theme.of(context).textTheme.bodySmall)),
                Text('₹${_amount(payment['amount']).toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              ],
            ),
            if ((payment['utr']?.toString().isNotEmpty ?? false)) Padding(padding: const EdgeInsets.only(top: 5), child: SelectableText('UPI reference: ${payment['utr']}', style: Theme.of(context).textTheme.bodySmall)),
            if ((payment['createdAt']?.toString().isNotEmpty ?? false)) Padding(padding: const EdgeInsets.only(top: 5), child: Text(payment['createdAt'].toString().replaceFirst('T', ' ').split('.').first, style: Theme.of(context).textTheme.bodySmall)),
            if (reviewable) Padding(padding: const EdgeInsets.only(top: 10), child: FilledButton.icon(onPressed: () => _verify(payment), icon: const Icon(Icons.verified_user_outlined), label: const Text('Verify bank credit'))),
            if (payment['reviewNote'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Verification note: ${payment['reviewNote']}', style: Theme.of(context).textTheme.bodySmall)),
          ],
        ),
      ),
    );
  }
}

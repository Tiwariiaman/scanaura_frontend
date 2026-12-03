import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_providers.dart';
import 'package:scanaura_frontend/features/operations/data/operations_repository.dart';

class CustomerTrackingScreen extends ConsumerStatefulWidget {
  const CustomerTrackingScreen({required this.qrCode, this.initialReference, this.initialPhone, super.key});
  final String qrCode;
  final String? initialReference;
  final String? initialPhone;
  @override ConsumerState<CustomerTrackingScreen> createState() => _CustomerTrackingScreenState();
}

class _CustomerTrackingScreenState extends ConsumerState<CustomerTrackingScreen> {
  final reference = TextEditingController();
  final phone = TextEditingController();
  bool loading = false;
  Map<String, dynamic>? result;
  String? error;
  bool isQueue = false;
  bool isAppointment = false;
  late final OperationsRepository repository;
  @override void initState() {
    super.initState();
    reference.text = widget.initialReference ?? '';
    phone.text = widget.initialPhone ?? '';
    repository = OperationsRepository(ref.read(apiClientProvider));
    if ((widget.initialReference ?? '').isNotEmpty && (widget.initialPhone ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => lookup());
    }
  }
  Future<void> lookup() async {
    if (reference.text.trim().isEmpty || phone.text.trim().isEmpty) { setState(() => error = 'Enter your tracking number and phone number.'); return; }
    setState(() { loading = true; error = null; result = null; });
    try {
      final code = reference.text.trim();
      final normalized = code.toUpperCase();
      final queue = normalized.startsWith('Q-');
      final appointment = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$').hasMatch(code);
      final data = queue
          ? await repository.trackQueue(widget.qrCode, normalized, phone.text.trim())
          : appointment
              ? await repository.trackAppointment(widget.qrCode, code, phone.text.trim())
              : await repository.trackOrder(widget.qrCode, normalized, phone.text.trim());
      if (mounted) setState(() { result = data; isQueue = queue; isAppointment = appointment; });
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => loading = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Track order, appointment or queue')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Enter the order number, appointment ID or queue code and the phone number used when submitting the request.'),
      const SizedBox(height: 16),
      TextField(controller: reference, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Order number / appointment ID / queue code', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number', border: OutlineInputBorder())),
      const SizedBox(height: 16),
      FilledButton(onPressed: loading ? null : lookup, child: loading ? const CircularProgressIndicator() : const Text('Track')),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      if (result != null) ...[
        const SizedBox(height: 24),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isQueue ? 'Queue status' : isAppointment ? 'Appointment status' : 'Order status', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(isQueue ? 'Token ${result!['tokenNumber'] ?? ''}' : isAppointment ? 'Appointment ${reference.text.trim()}' : 'Order ${result!['orderNumber'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
          ListTile(title: const Text('Current status'), subtitle: Text('${result!['status'] ?? 'UNKNOWN'}')),
          if (isQueue) ListTile(title: const Text('Customers ahead'), subtitle: Text('${result!['customersAhead'] ?? 0}'))
          else if (isAppointment) ...[
            ListTile(title: const Text('Service'), subtitle: Text('${result!['serviceName'] ?? '—'}')),
            ListTile(title: const Text('Appointment time'), subtitle: Text('${result!['startAt'] ?? result!['date'] ?? '—'}')),
            if (result!['endAt'] != null) ListTile(title: const Text('Ends at'), subtitle: Text('${result!['endAt']}')),
          ]
          else ListTile(title: const Text('Total'), subtitle: Text('₹${result!['grandTotal'] ?? '0'}')),
          const Text('Search again to refresh the latest status.'),
        ]))),
      ],
    ]),
  );
  @override void dispose() { reference.dispose(); phone.dispose(); super.dispose(); }
}

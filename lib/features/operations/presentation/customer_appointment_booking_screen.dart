import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../data/operations_repository.dart';

class CustomerAppointmentBookingScreen extends ConsumerStatefulWidget {
  const CustomerAppointmentBookingScreen({
    required this.qrCode,
    required this.serviceId,
    required this.serviceName,
    this.initialNote,
    super.key,
  });

  final String qrCode;
  final String serviceId;
  final String serviceName;
  final String? initialNote;

  @override
  ConsumerState<CustomerAppointmentBookingScreen> createState() =>
      _CustomerAppointmentBookingScreenState();
}

class _CustomerAppointmentBookingScreenState
    extends ConsumerState<CustomerAppointmentBookingScreen> {
  late final OperationsRepository repo;
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final note = TextEditingController();

  DateTime date = DateTime.now().add(const Duration(days: 1));
  List<dynamic> slots = [];
  String? selected;
  bool loading = false;
  bool submitting = false;
  bool submitted = false;
  String? createdAppointmentId;

  @override
  void initState() {
    super.initState();
    repo = OperationsRepository(ref.read(apiClientProvider));
    note.text = widget.initialNote ?? '';
    loadSlots();
  }

  String dateText(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  Future<void> loadSlots() async {
    setState(() {
      loading = true;
      selected = null;
      slots = [];
    });
    try {
      final result = await repo.publicSlots(
        widget.qrCode,
        widget.serviceId,
        dateText(date),
      );
      if (mounted) setState(() => slots = result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to load slots: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> chooseDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (value == null || !mounted) return;
    setState(() => date = value);
    await loadSlots();
  }

  Future<void> submit() async {
    if (name.text.trim().isEmpty || phone.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your name and a valid phone number.')),
      );
      return;
    }
    if (selected == null) return;
    setState(() => submitting = true);
    try {
      final created = await repo.requestAppointment(widget.qrCode, {
        'serviceId': widget.serviceId,
        'customerName': name.text.trim(),
        'customerPhone': phone.text.trim(),
        'customerEmail': email.text.trim().isEmpty ? null : email.text.trim(),
        'date': dateText(date),
        'startTime': selected,
        'note': note.text.trim(),
      });
      if (mounted) setState(() { submitted = true; createdAppointmentId = created['id']?.toString(); });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to submit request: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (submitted) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appointment request')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.check_circle_outline, size: 56, color: Colors.green),
            const SizedBox(height: 16),
            const Text('Appointment request sent. It is pending business owner approval.', textAlign: TextAlign.center),
            if (createdAppointmentId != null) ...[
              const SizedBox(height: 12),
              SelectableText('Appointment ID: $createdAppointmentId'),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.push('/q/${widget.qrCode}/track?reference=${Uri.encodeComponent(createdAppointmentId!)}&phone=${Uri.encodeComponent(phone.text.trim())}'),
                icon: const Icon(Icons.track_changes),
                label: const Text('Track appointment'),
              ),
            ],
          ]),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('Book ${widget.serviceName}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Appointment date'),
            subtitle: Text(dateText(date)),
            trailing: TextButton(
              onPressed: loading ? null : chooseDate,
              child: const Text('Change'),
            ),
          ),
          const SizedBox(height: 12),
          Text('Available time slots', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (slots.isEmpty)
            const Text('No available slots for this date.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: slots.map((raw) {
                final slot = Map<String, dynamic>.from(raw as Map);
                final time = slot['startTime']?.toString() ?? '';
                final label = time.length >= 5 ? time.substring(0, 5) : time;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected == time,
                  onSelected: (_) => setState(() => selected = time),
                );
              }).toList(),
            ),
          const SizedBox(height: 20),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone number'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email (optional)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: note,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: selected == null || submitting || loading ? null : submit,
            child: submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Request appointment'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    note.dispose();
    super.dispose();
  }
}

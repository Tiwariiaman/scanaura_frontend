import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../operations/data/hotel_error_message.dart';
import '../data/hotel_models.dart';


class HotelCustomerTrackingScreen extends ConsumerStatefulWidget {
  const HotelCustomerTrackingScreen({super.key, required this.businessSlug, this.initialReservationId, this.initialPhone});
  final String businessSlug;
  final String? initialReservationId;
  final String? initialPhone;

  @override
  ConsumerState<HotelCustomerTrackingScreen> createState() => _HotelCustomerTrackingScreenState();
}

class _HotelCustomerTrackingScreenState extends ConsumerState<HotelCustomerTrackingScreen> {
  late final TextEditingController _reservationId;
  late final TextEditingController _phone;
  bool _loading = false;
  bool _actionBusy = false;
  String? _error;
  Map<String, dynamic>? _tracking;
  HotelSettings? _settings;

  @override
  void initState() {
    super.initState();
    _reservationId = TextEditingController(text: widget.initialReservationId ?? '');
    _phone = TextEditingController(text: widget.initialPhone ?? '');
    if ((widget.initialReservationId ?? '').isNotEmpty && (widget.initialPhone ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
    }
  }

  Future<void> _lookup() async {
    if (_reservationId.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = 'Enter the short reservation reference and the primary guest mobile number.');
      return;
    }
    setState(() { _loading = true; _error = null; _tracking = null; });
    try {
      final repository = ref.read(hotelRepositoryProvider);
      final results = await Future.wait([
        repository.track(slug: widget.businessSlug, reservationId: _reservationId.text.trim(), phone: _phone.text.trim()),
        repository.publicSettings(widget.businessSlug),
      ]);
      if (mounted) setState(() { _tracking = results[0] as Map<String, dynamic>; _settings = results[1] as HotelSettings; });
    } catch (e) {
      if (mounted) setState(() => _error = hotelErrorMessage(e, fallback: 'Unable to load your booking. Check your details and try again.'));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _chooseReceptionPayment() async {
    setState(() => _actionBusy = true);
    try {
      await ref.read(hotelRepositoryProvider).choosePayment(
        slug: widget.businessSlug,
        reservationId: _reservationId.text.trim(),
        phone: _phone.text.trim(),
        paymentMethod: 'PAY_AT_RECEPTION',
      );
      await _lookup();
      _message('Pay at reception has been selected.');
    } catch (e) { if (mounted) _message('Unable to save payment option: ${hotelErrorMessage(e)}'); }
    finally { if (mounted) setState(() => _actionBusy = false); }
  }

  Future<void> _uploadDocument(HotelReservationGuest guest) async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'], withData: true);
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.single;
    if (file.bytes == null) { _message('Could not read selected file.'); return; }
    if (file.bytes!.length > 10 * 1024 * 1024) { _message('Each guest document must be 10 MB or smaller.'); return; }
    setState(() => _actionBusy = true);
    try {
      await ref.read(hotelRepositoryProvider).uploadGuestDocument(
        slug: widget.businessSlug,
        reservationId: _tracking?['reservationId']?.toString() ?? _reservationId.text.trim(),
        guestId: guest.id,
        phone: _phone.text.trim(),
        bytes: file.bytes!,
        fileName: file.name,
      );
      await _lookup();
      _message('Document uploaded securely.');
    } catch (e) { if (mounted) _message('Document upload failed: ${hotelErrorMessage(e)}'); }
    finally { if (mounted) setState(() => _actionBusy = false); }
  }

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  String _value(String key) => _tracking?[key]?.toString() ?? '—';

  Widget _statusCard(String status) {
    final message = switch (status) {
      'PENDING' => 'Your request is submitted. The hotel will review your details and assign a room.',
      'CONFIRMED' => 'Your booking is approved and a room has been assigned. Select how you will pay.',
      'AWAITING_PAYMENT' => 'Your booking is waiting for payment verification.',
      'CHECKED_IN' => 'Check-in successfully completed! For check-out, please contact reception.',
      'CHECKOUT_REQUESTED' => 'Your checkout request has been sent to the hotel manager. The manager will review your final bill, clear any pending dues and complete checkout.',
      'CHECKED_OUT' => 'Your stay is complete. Thank you for choosing this hotel.',
      'REJECTED' => 'The hotel could not approve this booking.',
      'CANCELLED' => 'This reservation has been cancelled.',
      'NO_SHOW' => 'This reservation was marked as no-show.',
      _ => 'Current reservation status: $status',
    };
    final color = switch (status) { 'CONFIRMED' || 'CHECKED_IN' || 'CHECKED_OUT' => Colors.green, 'REJECTED' || 'CANCELLED' || 'NO_SHOW' => Colors.red, _ => Colors.orange };
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Expanded(child: Text('Booking status', style: TextStyle(fontWeight: FontWeight.bold)),), Chip(label: Text(status), backgroundColor: color.withValues(alpha: .12), side: BorderSide(color: color))]),
      const SizedBox(height: 8), Text(message),
    ])));
  }

  Widget _guestDocuments() {
    final raw = _tracking?['guests'];
    if (raw is! List || raw.isEmpty) return const SizedBox.shrink();
    final guests = raw.whereType<Map>().map((e) => HotelReservationGuest.fromJson(Map<String, dynamic>.from(e))).toList();
    final pending = _value('status') == 'PENDING';
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Registered guests and documents', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      ...guests.map((g) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(g.documentUploaded ? Icons.verified_user : Icons.person_outline, color: g.documentUploaded ? Colors.green : null),
        title: Text('${g.name}${g.primaryGuest ? ' (Primary)' : ''}'),
        subtitle: Text('${g.documentType ?? 'Document type not selected'} · ${g.documentUploaded ? 'Document uploaded' : 'Document pending'}'),
        trailing: pending && !g.documentUploaded ? IconButton(tooltip: 'Upload document', onPressed: _actionBusy ? null : () => _uploadDocument(g), icon: const Icon(Icons.upload_file)) : null,
      )),
    ])));
  }

  bool _paymentAvailable(String method) => (_settings?.paymentOptions ?? const <Map<String, dynamic>>[]).any((option) =>
      option['fulfilmentType']?.toString().toUpperCase() == 'ROOM_RESERVATION' &&
      option['paymentMethod']?.toString().toUpperCase() == method &&
      option['enabled'] == true && option['available'] == true);

  bool get _paymentConfiguredButUnavailable => (_settings?.paymentOptions ?? const <Map<String, dynamic>>[]).any((option) =>
      option['fulfilmentType']?.toString().toUpperCase() == 'ROOM_RESERVATION' &&
      option['enabled'] == true && option['available'] != true);

  Widget _trackingCard() {
    final status = _value('status');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _statusCard(status),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Reservation details', style: TextStyle(fontWeight: FontWeight.bold)),
        ListTile(title: const Text('Reservation reference'), subtitle: SelectableText((_tracking?['referenceCode']?.toString().isNotEmpty ?? false) ? _value('referenceCode') : _value('reservationId'))),
        ListTile(title: const Text('Guest'), subtitle: Text(_value('guestName'))),
        ListTile(title: const Text('Room category'), subtitle: Text(_value('roomCategory'))),
        ListTile(title: const Text('Assigned room'), subtitle: Text(_value('roomNumber'))),
        ListTile(title: const Text('Stay'), subtitle: Text('${_value('checkInDate')} → ${_value('checkOutDate')}')),
        ListTile(title: const Text('Estimated amount'), subtitle: Text('₹${_value('quotedTotal')}')),
        ListTile(title: const Text('Payment'), subtitle: Text('${_value('paymentMethod')} · ${_value('paymentStatus')}')),
      ]))),
      _guestDocuments(),
      if (status == 'CONFIRMED' && (_tracking?['paymentMethod'] == null || _tracking?['paymentMethod'] == '')) ...[
        const SizedBox(height: 8),
        if (_paymentAvailable('PAY_AT_RECEPTION'))
          FilledButton.icon(onPressed: _actionBusy ? null : _chooseReceptionPayment, icon: const Icon(Icons.apartment), label: const Text('Pay at reception')),
        if (_paymentConfiguredButUnavailable)
          const Text('Online payment is enabled by the hotel but cannot be completed until ScanAura connects a payment gateway.', style: TextStyle(fontSize: 12)),
        if (!_paymentAvailable('PAY_AT_RECEPTION') && !_paymentConfiguredButUnavailable)
          const Text('The hotel has not enabled a payment method for this reservation. Please contact reception.'),
      ],
      if (status == 'CHECKED_IN') Card(
        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .55),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Check-in successfully completed! For check-out, please contact reception.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
      if (status == 'CHECKOUT_REQUESTED') const Text('Checkout request sent to the hotel manager. The manager will review your final bill, clear any pending dues and complete checkout.'),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: _loading ? null : _lookup, icon: const Icon(Icons.refresh), label: const Text('Refresh status')),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Track booking / stay')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Enter your reservation ID and the primary guest mobile number to view booking status.'),
      const SizedBox(height: 14),
      TextField(controller: _reservationId, decoration: const InputDecoration(labelText: 'Reservation reference (e.g. HT-ABC123)', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Primary guest mobile number', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      FilledButton(onPressed: _loading ? null : _lookup, child: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Track booking')),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      if (_tracking != null) ...[const SizedBox(height: 20), _trackingCard()],
    ]),
  );

  @override
  void dispose() { _reservationId.dispose(); _phone.dispose(); super.dispose(); }
}

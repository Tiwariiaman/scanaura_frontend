import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/network/image_upload_service.dart';
import '../data/hotel_models.dart';

class HotelDashboardScreen extends ConsumerStatefulWidget {
  const HotelDashboardScreen({super.key, this.initialTabIndex = 0});
  final int initialTabIndex;
  @override
  ConsumerState<HotelDashboardScreen> createState() => _HotelDashboardScreenState();
}

class _HotelDashboardScreenState extends ConsumerState<HotelDashboardScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late Future<List<HotelRoom>> _roomsFuture;
  late Future<List<HotelRoomType>> _typesFuture;
  late Future<List<HotelReservation>> _reservationsFuture;
  late Future<List<Map<String, dynamic>>> _guestsFuture;
  late Future<List<Map<String, dynamic>>> _checkoutFuture;
  late Future<HotelSettings> _settingsFuture;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this, initialIndex: widget.initialTabIndex.clamp(0, 4).toInt());
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _requestNotificationPermission());
  }

  Future<void> _requestNotificationPermission() async {
    try {
      final status = await Permission.notification.status;
      if (!status.isGranted && !status.isPermanentlyDenied) {
        await Permission.notification.request();
      }
    } catch (_) {
      // Browser/OS may not expose notification permission on this platform.
    }
  }

  void _load() {
    final repo = ref.read(hotelRepositoryProvider);
    _roomsFuture = repo.rooms();
    _typesFuture = repo.ownerRoomTypes();
    _reservationsFuture = repo.reservations();
    _guestsFuture = repo.activeGuests();
    _checkoutFuture = repo.checkoutRequests();
    _settingsFuture = repo.settings();
  }

  Future<void> _refresh() async {
    setState(_load);
    await Future.wait([_roomsFuture, _typesFuture, _reservationsFuture, _guestsFuture, _checkoutFuture, _settingsFuture]);
  }

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String _friendlyActionError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final message = data['message'] ?? data['error'] ?? data['detail'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString().trim();
        }
      }
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return 'The request timed out. Please try again.';
        case DioExceptionType.connectionError:
          return 'Unable to connect to the server. Check your internet connection.';
        case DioExceptionType.cancel:
          return 'The request was cancelled.';
        default:
          if (error.response?.statusCode == 401) {
            return 'Your session has expired. Please log in again.';
          }
          if (error.response?.statusCode == 403) {
            return 'You do not have permission to perform this action.';
          }
          if (error.response?.statusCode == 404) {
            return 'The requested hotel record was not found. Please refresh and try again.';
          }
          if (error.response?.statusCode == 409) {
            return 'This action conflicts with the current booking status. Refresh and try again.';
          }
          if (error.response?.statusCode != null && error.response!.statusCode! >= 500) {
            return 'The server could not complete this action. Please try again later.';
          }
          return 'Unable to complete this action. Please check the details and try again.';
      }
    }
    return error.toString().replaceFirst('Exception: ', '').trim();
  }

  Future<void> _runAction(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        setState(_load);
        _message(success);
      }
    } catch (error) {
      if (mounted) _message(_friendlyActionError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createRoomType() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final description = TextEditingController();
    final bed = TextEditingController(text: 'Double bed');
    final capacity = TextEditingController(text: '2');
    final beds = TextEditingController(text: '1');
    final price = TextEditingController();
    final facilityInput = TextEditingController();
    final commonFacilities = <String>['Wi-Fi', 'Air conditioning', 'Attached bathroom', 'Hot water', 'Television', 'Parking', 'Room service', 'Lift', 'Restaurant', 'Laundry', 'Balcony', 'Workspace'];
    final selectedFacilities = <String>{'Wi-Fi', 'Air conditioning', 'Attached bathroom'};
    List<PlatformFile> images = [];
    void addCustomFacility(StateSetter updateDialog) { final value = facilityInput.text.trim(); if (value.isNotEmpty) { updateDialog(() => selectedFacilities.add(value)); facilityInput.clear(); } }
    var saving = false;
    final result = await showDialog<bool>(context: context, barrierDismissible: !saving, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: const Text('Add room category'),
      content: SizedBox(width: 500, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Room category name'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
        TextFormField(controller: description, decoration: const InputDecoration(labelText: 'Description'), maxLines: 2),
        TextFormField(controller: bed, decoration: const InputDecoration(labelText: 'Bed configuration'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
        Row(children: [Expanded(child: TextFormField(controller: capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Guest capacity'), validator: _positiveInt)), const SizedBox(width: 8), Expanded(child: TextFormField(controller: beds, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Number of beds'), validator: _positiveInt))]),
        TextFormField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price per night (₹)'), validator: _positiveMoney),
        const Align(alignment: Alignment.centerLeft, child: Text('Common facilities')),
        Wrap(spacing: 6, runSpacing: 2, children: commonFacilities.map((facility) => FilterChip(
          label: Text(facility), selected: selectedFacilities.contains(facility),
          onSelected: saving ? null : (selected) => setDialogState(() { selected ? selectedFacilities.add(facility) : selectedFacilities.remove(facility); }),
        )).toList()),
        TextField(controller: facilityInput, decoration: InputDecoration(labelText: 'Add custom facility', suffixIcon: IconButton(onPressed: saving ? null : () => addCustomFacility(setDialogState), icon: const Icon(Icons.add_circle_outline))), onSubmitted: (_) => addCustomFacility(setDialogState)),
        if (selectedFacilities.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, children: selectedFacilities.where((f) => !commonFacilities.contains(f)).map((f) => InputChip(label: Text(f), onDeleted: saving ? null : () => setDialogState(() => selectedFacilities.remove(f)))).toList())),
        const SizedBox(height: 8),
        Row(children: [Expanded(child: Text('Room photos (${images.length}/4)')), TextButton.icon(onPressed: images.length >= 4 || saving ? null : () async {
          final pick = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: true, withData: true);
          if (pick != null) setDialogState(() => images = [...images, ...pick.files].take(4).toList());
        }, icon: const Icon(Icons.add_photo_alternate), label: const Text('Add photos'))]),
        if (images.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, children: images.map((e) => Chip(label: SizedBox(width: 120, child: Text(e.name, overflow: TextOverflow.ellipsis)), onDeleted: saving ? null : () => setDialogState(() => images.remove(e)))).toList())),
      ])))),
      actions: [TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: saving ? null : () async {
        if (!formKey.currentState!.validate()) return;
        setDialogState(() => saving = true);
        try {
          final urls = <String>[];
          final upload = ref.read(imageUploadServiceProvider);
          for (final file in images) {
            final bytes = file.bytes;
            if (bytes == null) throw Exception('Could not read ${file.name}. Please select it again.');
            final uploaded = await upload.uploadGalleryImage(Uint8List.fromList(bytes), file.name);
            urls.add(uploaded.imageUrl);
          }
          final tags = selectedFacilities.toList()..sort();
          await ref.read(hotelRepositoryProvider).createRoomType({
            'name': name.text.trim(), 'description': description.text.trim(), 'bedConfiguration': bed.text.trim(),
            'capacity': int.parse(capacity.text), 'bedCount': int.parse(beds.text), 'pricePerNight': double.parse(price.text),
            'images': urls, 'facilities': tags,
          });
          if (dialogContext.mounted) Navigator.pop(dialogContext, true);
        } catch (e) { setDialogState(() { saving = false; }); if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Unable to create category: $e'))); }
      }, child: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save category'))],
    )));
    name.dispose(); description.dispose(); bed.dispose(); capacity.dispose(); beds.dispose(); price.dispose(); facilityInput.dispose();
    if (result == true && mounted) setState(_load);
  }

  String? _positiveInt(String? value) => int.tryParse(value ?? '') == null || int.parse(value!) < 1 ? 'Enter a positive number' : null;
  String? _positiveMoney(String? value) => double.tryParse(value ?? '') == null || double.parse(value!) <= 0 ? 'Enter a valid amount' : null;

  Future<void> _createPhysicalRoom(List<HotelRoomType> types) async {
    if (types.isEmpty) { _message('Create a room category first.'); return; }
    final number = TextEditingController();
    final floor = TextEditingController();
    String? typeId = types.first.id;
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: const Text('Add physical rooms'),
      content: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: number, maxLines: 2, decoration: const InputDecoration(labelText: 'Room numbers', hintText: '101-107, 201, 202', helperText: 'Enter comma-separated numbers or numeric ranges.'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter at least one room number' : null),
        TextFormField(controller: floor, decoration: const InputDecoration(labelText: 'Floor (optional)')),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(value: typeId, decoration: const InputDecoration(labelText: 'Room category'), items: types.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))).toList(), onChanged: (v) => setDialogState(() => typeId = v)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate() || typeId == null) return;
        try {
          final roomNumbers = _parseRoomNumbers(number.text);
          if (roomNumbers.isEmpty) throw Exception('Enter at least one valid room number.');
          if (roomNumbers.length > 100) throw Exception('Add up to 100 rooms per batch.');
          await ref.read(hotelRepositoryProvider).createPhysicalRooms(roomNumbers: roomNumbers, roomTypeId: typeId!, floor: floor.text.trim().isEmpty ? null : floor.text.trim());
          if (dialogContext.mounted) Navigator.pop(dialogContext, true);
        } catch (e) { if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(e.toString()))); }
      }, child: const Text('Save rooms'))],
    )));
    number.dispose(); floor.dispose();
    if (result == true && mounted) setState(_load);
  }

  List<String> _parseRoomNumbers(String input) {
    final result = <String>{};
    for (final rawToken in input.split(RegExp(r'[,\n]'))) {
      final token = rawToken.trim();
      if (token.isEmpty) continue;
      final range = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(token);
      if (range == null) { result.add(token); continue; }
      final startText = range.group(1)!;
      final endText = range.group(2)!;
      final start = int.parse(startText);
      final end = int.parse(endText);
      if (end < start || end - start > 99) throw FormatException('Invalid room range: $token');
      for (var value = start; value <= end; value++) {
        result.add(value.toString().padLeft(startText.length, '0'));
      }
    }
    return result.toList(growable: false);
  }

  Future<void> _assignAndApprove(HotelReservation reservation) async {
    final rooms = await ref.read(hotelRepositoryProvider).rooms();
    if (!mounted) return;
    final candidates = rooms.where((r) => r.active && const {'AVAILABLE', 'RESERVED'}.contains(r.status) && r.roomType.toLowerCase() == reservation.roomType.toLowerCase()).toList();
    if (candidates.isEmpty) { _message('No available physical room of category ${reservation.roomType} was found.'); return; }
    String? selected = candidates.first.id;
    final note = TextEditingController();
    final result = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: const Text('Assign room and approve'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Booking ${reservation.id}\n${reservation.guestName} · ${reservation.roomType}'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(value: selected, decoration: const InputDecoration(labelText: 'Available physical room'), items: candidates.map((r) => DropdownMenuItem(value: r.id, child: Text('${r.roomNumber}${r.floor == null ? '' : ' · Floor ${r.floor}'}'))).toList(), onChanged: (v) => setDialogState(() => selected = v)),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'Owner note (optional)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: selected == null ? null : () async {
        try { await ref.read(hotelRepositoryProvider).assignAndApprove(reservation.id, selected!, note: note.text.trim()); if (dialogContext.mounted) Navigator.pop(dialogContext, true); }
        catch (e) { if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(e.toString()))); }
      }, child: const Text('Approve booking'))],
    )));
    note.dispose();
    if (result == true && mounted) { setState(_load); _message('Room assigned and reservation approved. Customer can now choose payment.'); }
  }

  Future<void> _showDocuments(HotelReservation reservation) async {
    try {
      final documents = await ref.read(hotelRepositoryProvider).reservationDocuments(reservation.id);
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
        title: const Text('Guest identity documents'),
        content: SizedBox(width: 500, child: documents.isEmpty ? const Text('No documents uploaded yet.') : ListView(shrinkWrap: true, children: documents.map((doc) => ListTile(
          leading: const Icon(Icons.description_outlined),
          title: Text(doc['guestName']?.toString() ?? 'Guest'),
          subtitle: Text('${doc['documentType'] ?? 'Document'} · ${doc['originalFilename'] ?? ''}'),
          trailing: IconButton(icon: const Icon(Icons.download), tooltip: 'Open / share document', onPressed: () async {
            try {
              final file = await ref.read(hotelRepositoryProvider).guestDocument(doc['id'].toString());
              final safeName = (doc['originalFilename']?.toString() ?? 'guest-document').replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
              await SharePlus.instance.share(ShareParams(
                files: [XFile.fromData(file.bytes, name: safeName, mimeType: file.contentType)],
                text: 'Guest document for ${doc['guestName'] ?? 'reservation'}',
              ));
            } catch (e) { if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('Unable to open document: $e'))); }
          }),
        )).toList())),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))],
      ));
    } catch (e) { if (mounted) _message('Unable to load guest documents: $e'); }
  }

  Widget _bookingsTab() => FutureBuilder<List<HotelReservation>>(
    future: _reservationsFuture,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _errorView(snapshot.error.toString());
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final rows = snapshot.data!;
      if (rows.isEmpty) return const Center(child: Text('No booking requests yet.'));
      return ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, i) {
        final r = rows[i];
        return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(r.guestName, style: Theme.of(context).textTheme.titleMedium)), Chip(label: Text(r.status))]),
          Text('${r.roomType} · ${r.guestCount} guests'),
          Text('${r.checkInDate} → ${r.checkOutDate} · ₹${r.quotedTotal.toStringAsFixed(2)}'),
          if (r.roomNumber != null) Text('Assigned room: ${r.roomNumber}'),
          if (r.guestPhone != null) Text('Primary phone: ${r.guestPhone}'),
          if (r.status == 'CONFIRMED') Text('Payment: ${r.paymentMethod ?? 'Awaiting customer choice'} · ${r.paymentStatus ?? 'PENDING'}'),
          if (r.guests.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Guests: ${r.guests.map((g) => '${g.name}${g.documentUploaded ? ' ✓' : ' (document pending)'}').join(', ')}', style: const TextStyle(fontSize: 12)),
          ],
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(onPressed: () => _showDocuments(r), icon: const Icon(Icons.folder_open), label: const Text('View documents')),
            if (r.status == 'PENDING') ...[
              FilledButton.icon(onPressed: _busy ? null : () => _assignAndApprove(r), icon: const Icon(Icons.meeting_room), label: const Text('Assign & approve')),
              TextButton(onPressed: _busy ? null : () => _runAction(() => ref.read(hotelRepositoryProvider).reject(r.id), 'Reservation rejected.'), child: const Text('Reject')),
            ],
            if (r.status == 'CONFIRMED' && r.paymentMethod == 'PAY_AT_RECEPTION')
              FilledButton.icon(onPressed: _busy ? null : () => _runAction(() => ref.read(hotelRepositoryProvider).checkIn(r.id), 'Guest checked in.'), icon: const Icon(Icons.login), label: const Text('Check in')),
            if (r.status == 'CONFIRMED' && r.paymentMethod == 'ONLINE' && r.paymentStatus == 'PAID')
              FilledButton.icon(onPressed: _busy ? null : () => _runAction(() => ref.read(hotelRepositoryProvider).checkIn(r.id), 'Guest checked in.'), icon: const Icon(Icons.login), label: const Text('Check in')),
            if (r.status == 'CONFIRMED' && r.paymentMethod == null)
              const Text('Waiting for the customer to select Pay at reception or online payment.'),
            if (r.status == 'CONFIRMED' && r.paymentMethod == 'ONLINE' && r.paymentStatus != 'PAID')
              const Text('Waiting for verified online payment before check-in.'),
          ]),
        ])));
      });
    },
  );

  Widget _roomsTab() => ListView(padding: const EdgeInsets.all(12), children: [
    Row(children: [Expanded(child: Text('Room categories', style: Theme.of(context).textTheme.titleLarge)), FilledButton.icon(onPressed: _busy ? null : _createRoomType, icon: const Icon(Icons.add), label: const Text('Add'))]),
    FutureBuilder<List<HotelRoomType>>(future: _typesFuture, builder: (context, snapshot) {
      if (snapshot.hasError) return _errorView(snapshot.error.toString());
      if (!snapshot.hasData) return const LinearProgressIndicator();
      if (snapshot.data!.isEmpty) return const Padding(padding: EdgeInsets.all(12), child: Text('Create categories such as Single, Double, Triple or Family room.'));
      return Column(children: snapshot.data!.map((t) => Card(child: ListTile(
        leading: t.images.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(t.images.first, width: 54, height: 54, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.hotel))) : const Icon(Icons.hotel),
        title: Text(t.name), subtitle: Text('${t.bedConfiguration} · ${t.capacity} guests · ₹${t.pricePerNight.toStringAsFixed(0)}/night · ${t.availableRooms} available'),
      ))).toList());
    }),
    const Divider(height: 32),
    Row(children: [Expanded(child: Text('Physical room numbers', style: Theme.of(context).textTheme.titleLarge)), TextButton.icon(onPressed: _busy ? null : () async { final types = await ref.read(hotelRepositoryProvider).ownerRoomTypes(); if (mounted) await _createPhysicalRoom(types); }, icon: const Icon(Icons.add), label: const Text('Add room'))]),
    FutureBuilder<List<HotelRoom>>(future: _roomsFuture, builder: (context, snapshot) {
      if (snapshot.hasError) return _errorView(snapshot.error.toString());
      if (!snapshot.hasData) return const LinearProgressIndicator();
      if (snapshot.data!.isEmpty) return const Padding(padding: EdgeInsets.all(12), child: Text('No physical rooms configured.'));
      return Column(children: snapshot.data!.map((r) => Card(child: ListTile(
        leading: const Icon(Icons.door_front_door_outlined), title: Text('Room ${r.roomNumber}'),
        subtitle: Text('${r.roomType} · ${r.status} · ${r.capacity} guests${r.floor == null ? '' : ' · Floor ${r.floor}'}'),
        trailing: r.status == 'CLEANING' ? TextButton(onPressed: _busy ? null : () => _runAction(() => ref.read(hotelRepositoryProvider).markRoomClean(r.id), 'Room marked available.'), child: const Text('Mark clean')) : null,
      ))).toList());
    }),
  ]);

  Widget _checkoutTab() => FutureBuilder<List<Map<String, dynamic>>>(future: _checkoutFuture, builder: (context, snapshot) {
    if (snapshot.hasError) return _errorView(snapshot.error.toString());
    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
    final requests = snapshot.data!;
    if (requests.isEmpty) return const Center(child: Text('No pending checkout requests.'));
    return ListView(padding: const EdgeInsets.all(12), children: requests.map((r) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(r['guestName']?.toString() ?? 'Guest', style: Theme.of(context).textTheme.titleMedium),
      Text('Room ${r['roomNumber'] ?? '—'} · Reservation ${r['reservationId'] ?? ''}'),
      Text('Requested: ${r['requestedAt'] ?? ''}'),
      const Divider(),
      _billRow('Room charges', r['roomCharges']),
      _billRow('Additional charges', r['additionalCharges']),
      _billRow('Payments received', r['paymentsReceived']),
      const Divider(),
      _billRow('Balance due', r['balanceDue'], bold: true),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        FilledButton(onPressed: _busy ? null : () => _runAction(() => ref.read(hotelRepositoryProvider).approveCheckout(r['id'].toString()), 'Checkout approved. Room moved to cleaning.'), child: const Text('Approve checkout')),
        TextButton(onPressed: _busy ? null : () => _runAction(() => ref.read(hotelRepositoryProvider).rejectCheckout(r['id'].toString()), 'Checkout request rejected.'), child: const Text('Reject request')),
      ]),
    ])))).toList());
  });

  Widget _billRow(String label, dynamic amount, {bool bold = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))), Text('₹${amount ?? '0.00'}', style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))]));

  Future<void> _showFolio(Map<String, dynamic> guest) async {
    final guestId = guest['id']?.toString() ?? '';
    if (guestId.isEmpty) return;
    try {
      final folio = await ref.read(hotelRepositoryProvider).folio(guestId);
      if (!mounted) return;
      final items = (folio['items'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      final due = (folio['totalOpenAmount'] as num?)?.toDouble() ?? 0;
      await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
        title: Text('Folio · ${guest['name'] ?? 'Guest'}'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Room ${guest['roomNumber'] ?? '—'} · ${guest['phone'] ?? ''}'),
          const Divider(),
          if (items.isEmpty) const Text('No folio entries yet.'),
          ...items.map((item) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(item['description']?.toString() ?? 'Charge'), subtitle: Text('${item['status'] ?? ''} · ${item['createdAt'] ?? ''}'), trailing: Text('₹${item['amount'] ?? '0'}'))),
          const Divider(),
          Row(children: [const Expanded(child: Text('Outstanding balance', style: TextStyle(fontWeight: FontWeight.bold))), Text('₹${due.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold))]),
        ]))),
        actions: [
          TextButton(onPressed: () async { Navigator.pop(dialogContext); await _addFolioCharge(guestId); }, child: const Text('Add charge')),
          if (due > 0) FilledButton(onPressed: () async { Navigator.pop(dialogContext); await _recordFolioPayment(guestId, due); }, child: const Text('Record payment')),
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
        ],
      ));
    } catch (e) { if (mounted) _message('Unable to load folio: $e'); }
  }

  Future<void> _addFolioCharge(String guestId) async {
    final description = TextEditingController();
    final amount = TextEditingController();
    final form = GlobalKey<FormState>();
    final result = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Add guest charge'),
      content: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: description, decoration: const InputDecoration(labelText: 'Description'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
        TextFormField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (₹)'), validator: _positiveMoney),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: () async {
        if (!form.currentState!.validate()) return;
        try { await ref.read(hotelRepositoryProvider).addFolioCharge(guestId, description: description.text.trim(), amount: double.parse(amount.text)); if (dialogContext.mounted) Navigator.pop(dialogContext, true); }
        catch (e) { if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(e.toString()))); }
      }, child: const Text('Add charge'))],
    ));
    description.dispose(); amount.dispose();
    if (result == true && mounted) { setState(_load); _message('Charge added to the guest folio.'); }
  }

  Future<void> _recordFolioPayment(String guestId, double due) async {
    String method = 'CASH';
    final reference = TextEditingController();
    final result = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: const Text('Record reception payment'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Outstanding amount: ₹${due.toStringAsFixed(2)}'),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(value: method, decoration: const InputDecoration(labelText: 'Payment method'), items: const [DropdownMenuItem(value: 'CASH', child: Text('Cash')), DropdownMenuItem(value: 'UPI', child: Text('UPI')), DropdownMenuItem(value: 'CARD', child: Text('Card')), DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank transfer')), DropdownMenuItem(value: 'OTHER', child: Text('Other'))], onChanged: (v) => setDialogState(() => method = v ?? 'CASH')),
        TextField(controller: reference, decoration: const InputDecoration(labelText: 'Reference (optional)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: () async {
        try { await ref.read(hotelRepositoryProvider).recordFolioPayment(guestId, amount: due, method: method, reference: reference.text.trim().isEmpty ? null : reference.text.trim()); if (dialogContext.mounted) Navigator.pop(dialogContext, true); }
        catch (e) { if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(e.toString()))); }
      }, child: const Text('Record full payment'))],
    )));
    reference.dispose();
    if (result == true && mounted) { setState(_load); _message('Payment recorded and open folio charges settled.'); }
  }

  Widget _guestsTab() => FutureBuilder<List<Map<String, dynamic>>>(future: _guestsFuture, builder: (context, snapshot) {
    if (snapshot.hasError) return _errorView(snapshot.error.toString());
    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
    final guests = snapshot.data!;
    if (guests.isEmpty) return const Center(child: Text('No guest check-ins yet.'));
    return ListView(padding: const EdgeInsets.all(12), children: guests.map((g) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(g['name']?.toString() ?? 'Guest', style: Theme.of(context).textTheme.titleMedium)), Chip(label: Text(g['checkedOutAt'] == null ? 'IN HOUSE' : 'CHECKED OUT'))]),
      Text('Room ${g['roomNumber'] ?? '—'} · ${g['phone'] ?? ''}'),
      Text('Check-in: ${g['checkedInAt'] ?? '—'}'),
      Wrap(spacing: 8, children: [
        OutlinedButton.icon(onPressed: () => _showFolio(g), icon: const Icon(Icons.receipt_long), label: const Text('View folio / payment')),
        if (g['checkedOutAt'] == null)
          FilledButton.icon(
            onPressed: _busy ? null : () => _runAction(
              () => ref.read(hotelRepositoryProvider).checkOut(g['id'].toString()),
              'Guest checked out. Room moved to cleaning.',
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Check out'),
          ),
      ]),
    ])))).toList());
  });

  Widget _settingsTab() => FutureBuilder<HotelSettings>(future: _settingsFuture, builder: (context, snapshot) {
    if (snapshot.hasError) return _errorView(snapshot.error.toString());
    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
    return _HotelSettingsEditor(settings: snapshot.data!, onSave: (updated) => _runAction(() => ref.read(hotelRepositoryProvider).saveSettings(updated), 'Hotel settings saved.'));
  });

  Widget _errorView(String message) => Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(message, textAlign: TextAlign.center)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hotel management'), actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))], bottom: TabBar(controller: _tabs, isScrollable: true, tabs: const [Tab(text: 'Bookings'), Tab(text: 'Rooms'), Tab(text: 'Guests & folio'), Tab(text: 'Checkout'), Tab(text: 'Settings')])),
    body: TabBarView(controller: _tabs, children: [_bookingsTab(), _roomsTab(), _guestsTab(), _checkoutTab(), _settingsTab()]),
  );

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }
}

class _HotelSettingsEditor extends StatefulWidget {
  const _HotelSettingsEditor({required this.settings, required this.onSave});
  final HotelSettings settings;
  final ValueChanged<HotelSettings> onSave;
  @override State<_HotelSettingsEditor> createState() => _HotelSettingsEditorState();
}

class _HotelSettingsEditorState extends State<_HotelSettingsEditor> {
  late TimeOfDay checkIn;
  late TimeOfDay checkOut;
  late bool requireDocuments;
  late int earlyGrace;
  late int lateGrace;
  bool saving = false;
  @override void initState() { super.initState(); checkIn = _parse(widget.settings.checkInTime); checkOut = _parse(widget.settings.checkOutTime); requireDocuments = widget.settings.requireGuestDocuments; earlyGrace = widget.settings.earlyCheckInGraceMinutes; lateGrace = widget.settings.lateCheckOutGraceMinutes; }
  TimeOfDay _parse(String value) { final parts = value.split(':'); return TimeOfDay(hour: int.tryParse(parts.first) ?? 12, minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0); }
  String _format(TimeOfDay value) => '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}:00';
  Future<void> _pick(bool isCheckIn) async { final picked = await showTimePicker(context: context, initialTime: isCheckIn ? checkIn : checkOut); if (picked != null) setState(() { if (isCheckIn) { checkIn = picked; } else { checkOut = picked; } }); }
  @override Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    Text('Hotel timings', style: Theme.of(context).textTheme.titleLarge),
    Card(child: ListTile(leading: const Icon(Icons.login), title: const Text('Default check-in time'), subtitle: Text(checkIn.format(context)), trailing: const Icon(Icons.edit), onTap: () => _pick(true))),
    Card(child: ListTile(leading: const Icon(Icons.logout), title: const Text('Default check-out time'), subtitle: Text(checkOut.format(context)), trailing: const Icon(Icons.edit), onTap: () => _pick(false))),
    SwitchListTile(value: requireDocuments, onChanged: (v) => setState(() => requireDocuments = v), title: const Text('Require guest identity documents'), subtitle: const Text('Each guest must upload a document before owner approval.')),
    const SizedBox(height: 12),
    Text('Grace periods (minutes)', style: Theme.of(context).textTheme.titleMedium),
    DropdownButtonFormField<int>(value: earlyGrace, decoration: const InputDecoration(labelText: 'Early check-in grace'), items: [0, 15, 30, 60, 120].map((v) => DropdownMenuItem(value: v, child: Text('$v minutes'))).toList(), onChanged: (v) => setState(() => earlyGrace = v ?? 0)),
    const SizedBox(height: 12),
    DropdownButtonFormField<int>(value: lateGrace, decoration: const InputDecoration(labelText: 'Late check-out grace'), items: [0, 15, 30, 60, 120].map((v) => DropdownMenuItem(value: v, child: Text('$v minutes'))).toList(), onChanged: (v) => setState(() => lateGrace = v ?? 0)),
    const SizedBox(height: 18),
    FilledButton.icon(onPressed: saving ? null : () { widget.onSave(HotelSettings(checkInTime: _format(checkIn), checkOutTime: _format(checkOut), requireGuestDocuments: requireDocuments, earlyCheckInGraceMinutes: earlyGrace, lateCheckOutGraceMinutes: lateGrace)); }, icon: const Icon(Icons.save), label: const Text('Save hotel settings')),
    const SizedBox(height: 8),
    const Text('Default timings are 12:00 PM check-in and 11:00 AM check-out. You can configure these for your hotel.', style: TextStyle(fontSize: 12)),
  ]);
}

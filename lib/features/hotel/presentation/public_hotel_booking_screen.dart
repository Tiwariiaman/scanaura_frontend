import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../data/hotel_models.dart';

class PublicHotelBookingScreen extends ConsumerStatefulWidget {
  const PublicHotelBookingScreen({super.key, required this.businessSlug});

  final String businessSlug;

  @override
  ConsumerState<PublicHotelBookingScreen> createState() =>
      _PublicHotelBookingScreenState();
}

class _PublicHotelBookingScreenState
    extends ConsumerState<PublicHotelBookingScreen> {
  List<HotelRoomType> _roomTypes = [];
  HotelSettings? _settings;
  DateTime? _checkIn;
  DateTime? _checkOut;
  bool _loading = true;
  bool _refreshingAvailability = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repository = ref.read(hotelRepositoryProvider);
      final values = await Future.wait([
        repository.publicRoomTypes(widget.businessSlug),
        repository.publicSettings(widget.businessSlug),
      ]);
      if (!mounted) return;
      setState(() {
        _roomTypes = values[0] as List<HotelRoomType>;
        _settings = values[1] as HotelSettings;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(
          2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime? date) =>
      date == null
          ? 'Choose date'
          : '${date.day.toString().padLeft(2, '0')} ${_month(date.month)} ${date
          .year}';

  String _month(int month) =>
      const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ][month - 1];

  int get _nights =>
      _checkIn == null || _checkOut == null
          ? 0
          : _checkOut!.difference(_checkIn!).inDays;

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? minimum}) async {
    final today = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: current ??
          (minimum ?? DateTime(today.year, today.month, today.day)),
      firstDate: minimum ?? DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 730)),
    );
  }

  Future<void> _changeStayDates() async {
    final checkIn = await _pickDate(_checkIn);
    if (checkIn == null || !mounted) return;
    final checkOut = await _pickDate(
      _checkOut != null && _checkOut!.isAfter(checkIn) ? _checkOut : null,
      minimum: checkIn.add(const Duration(days: 1)),
    );
    if (checkOut == null || !mounted) return;
    setState(() {
      _checkIn = checkIn;
      _checkOut = checkOut;
      _refreshingAvailability = true;
      _error = null;
    });
    try {
      final rooms = await ref.read(hotelRepositoryProvider).publicRoomTypes(
        widget.businessSlug,
        checkIn: checkIn,
        checkOut: checkOut,
      );
      if (!mounted) return;
      setState(() => _roomTypes = rooms);
    } catch (error) {
      if (mounted) setState(() =>
      _error = 'Availability could not be refreshed: $error');
    } finally {
      if (mounted) setState(() => _refreshingAvailability = false);
    }
  }

  Future<void> _book(HotelRoomType room) async {
    if (_checkIn == null || _checkOut == null ||
        !_checkOut!.isAfter(_checkIn!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Choose your check-in and check-out dates first.')),
      );
      return;
    }
    if (room.availableRooms <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(
            'This room category is not available for those dates.')),
      );
      return;
    }

    final result = await showModalBottomSheet<_HotelBookingResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) =>
          _HotelBookingFormSheet(
            businessSlug: widget.businessSlug,
            room: room,
            checkIn: _checkIn!,
            checkOut: _checkOut!,
            settings: _settings,
            onConflict: () async {
              final refreshed = await ref
                  .read(hotelRepositoryProvider)
                  .publicRoomTypes(
                widget.businessSlug,
                checkIn: _checkIn,
                checkOut: _checkOut,
              );
              if (mounted) setState(() => _roomTypes = refreshed);
            },
          ),
    );
    if (result == null || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) =>
          AlertDialog(
            icon: const Icon(
                Icons.check_circle_outline, color: Colors.green, size: 38),
            title: const Text('Booking request received'),
            content: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      'The hotel will review your request and assign a physical room before confirming your stay.'),
                  const SizedBox(height: 12),
                  Text('Reservation ID', style: Theme
                      .of(context)
                      .textTheme
                      .labelMedium),
                  SelectableText(result.reservation.referenceCode.isNotEmpty ? result.reservation.referenceCode : result.reservation.id),
                  if (result.documentWarnings.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                        'Your booking was submitted, but some identity documents did not upload. Please retry from the booking tracking page before hotel approval.',
                        style: TextStyle(color: Colors.deepOrange)),
                  ],
                ]),
            actions: [
              TextButton(onPressed: () {
                Navigator.pop(dialogContext);
                _load();
              }, child: const Text('Close')),
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  context.push('/hotel/track/${widget
                      .businessSlug}?reservationId=${result.reservation
                      .referenceCode}&phone=${Uri.encodeComponent(result.primaryPhone)}');
                },
                child: const Text('Track booking'),
              ),
            ],
          ),
    );
  }

  Widget _dateSelector() {
    final hasDates = _checkIn != null && _checkOut != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme
            .of(context)
            .colorScheme
            .surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Theme
            .of(context)
            .colorScheme
            .outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.calendar_month_rounded, color: Theme
              .of(context)
              .colorScheme
              .primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Plan your stay', style: Theme
              .of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800))),
          if (_refreshingAvailability) const SizedBox(width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _DateChoice(label: 'CHECK-IN',
              value: _displayDate(_checkIn),
              icon: Icons.login_rounded)),
          const SizedBox(width: 10),
          Expanded(child: _DateChoice(label: 'CHECK-OUT',
              value: _displayDate(_checkOut),
              icon: Icons.logout_rounded)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text(hasDates ? '$_nights ${_nights == 1
              ? 'night'
              : 'nights'} selected' : 'Select dates to see availability',
              style: Theme
                  .of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Theme
                  .of(context)
                  .colorScheme
                  .onSurfaceVariant))),
          TextButton.icon(
              onPressed: _refreshingAvailability ? null : _changeStayDates,
              icon: const Icon(Icons.edit_calendar_rounded, size: 18),
              label: Text(hasDates ? 'Change dates' : 'Choose dates')),
        ]),
      ]),
    );
  }

  Widget _responsiveRoomCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1050 ? 3 : width >= 650 ? 2 : 1;
        const spacing = 16.0;
        final cardWidth = (width - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: _roomTypes
              .map((room) => SizedBox(
                    width: cardWidth,
                    child: _roomCard(room),
                  ))
              .toList(),
        );
      },
    );
  }

  Widget _roomCard(HotelRoomType room) {
    final datesSelected = _checkIn != null && _checkOut != null;
    final available = !datesSelected || room.availableRooms > 0;
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .045),
              blurRadius: 24,
              offset: const Offset(0, 8))
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AutoSwipeRoomGallery(images: room.images, height: 210),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(room.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800))),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('₹${room.pricePerNight.toStringAsFixed(0)}',
                    style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary)),
                Text('per night', style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant)),
              ]),
            ]),
            if (room.description
                ?.trim()
                .isNotEmpty == true) ...[
              const SizedBox(height: 7),
              Text(room.description!, maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _InfoPill(icon: Icons.bed_outlined, label: room.bedConfiguration),
              _InfoPill(icon: Icons.people_alt_outlined,
                  label: '${room.capacity} guests'),
              _InfoPill(icon: Icons.bedroom_parent_outlined,
                  label: '${room.bedCount} beds'),
              _InfoPill(icon: Icons.meeting_room_outlined,
                  label: _checkIn == null ? '${room
                      .availableRooms} available now' : '${room
                      .availableRooms} available'),
            ]),
            if (room.facilities.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('ROOM FACILITIES',
                  style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: .8,
                      color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 8),
              Wrap(spacing: 7,
                  runSpacing: 7,
                  children: room.facilities.map((facility) =>
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11,
                            vertical: 7),
                        decoration: BoxDecoration(color: theme.colorScheme
                            .surfaceContainerHighest.withValues(alpha: .7),
                            borderRadius: BorderRadius.circular(30)),
                        child: Text(facility,
                            style: theme.textTheme.labelMedium),
                      )).toList()),
            ],
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: available
                  ? () => datesSelected ? _book(room) : _changeStayDates()
                  : null,
              icon: const Icon(Icons.calendar_month_rounded),
              label: Text(!datesSelected
                  ? 'Choose stay dates'
                  : available
                  ? 'Book this room'
                  : 'Not available for selected dates'),
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15))),
            )),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Explore rooms'),
          centerTitle: false,
          actions: [
            IconButton(onPressed: _loading ? null : _load,
                tooltip: 'Refresh rooms',
                icon: const Icon(Icons.refresh_rounded))
          ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _roomTypes.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                FilledButton.icon(onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'))
              ])))
          : RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withValues(alpha: .78)
                ], begin: Alignment.topLeft, end: Alignment.bottomRight),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(
                    Icons.hotel_class_rounded, color: Colors.white, size: 30),
                const SizedBox(height: 12),
                Text('Find your perfect stay',
                    style: theme.textTheme.headlineSmall?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(
                    'Explore room photos, compare facilities and send a booking request in a few simple steps.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: .92),
                        height: 1.4)),
                if (_settings != null) ...[
                  const SizedBox(height: 14),
                  Row(children: [
                    const Icon(
                        Icons.schedule_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 7),
                    Text('Check-in ${_settings!.checkInTime.substring(
                        0, 5)}  ·  Check-out ${_settings!.checkOutTime
                        .substring(0, 5)}', style: theme.textTheme.labelLarge
                        ?.copyWith(color: Colors.white)),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 18),
            _dateSelector(),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: Text('Choose your room',
                  style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900))),
              Text('${_roomTypes.length} ${_roomTypes.length == 1
                  ? 'category'
                  : 'categories'}',
                  style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
            ]),
            const SizedBox(height: 12),
            if (_error != null) Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                    _error!, style: TextStyle(color: theme.colorScheme.error))),
            if (_roomTypes.isEmpty) Container(padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(18)),
                child: const Column(children: [
                  Icon(Icons.bedroom_child_outlined, size: 42),
                  SizedBox(height: 8),
                  Text('No rooms are published yet. Please check back later.')
                ]))
            else
              _responsiveRoomCards(),
            const SizedBox(height: 8),
            Text(
                'Your request is confirmed only after the hotel reviews it and assigns a physical room. You will select the payment method after approval.',
                style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant, height: 1.45),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _DateChoice extends StatelessWidget {
  const _DateChoice(
      {required this.label, required this.value, required this.icon});

  final String label, value;
  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Theme
            .of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: .55), borderRadius: BorderRadius.circular(15)),
        child: Row(children: [
          Icon(icon, size: 19, color: Theme
              .of(context)
              .colorScheme
              .primary),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme
                    .of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: .5)),
                const SizedBox(height: 3),
                Text(value, style: Theme
                    .of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w700))
              ]))
        ]),
      );
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(color: Theme
            .of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: .58), borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15),
              const SizedBox(width: 5),
              Text(label, style: Theme
                  .of(context)
                  .textTheme
                  .labelMedium)
            ]),
      );
}

class AutoSwipeRoomGallery extends StatefulWidget {
  const AutoSwipeRoomGallery({
    super.key,
    required this.images,
    this.height = 230,
  });

  final List<String> images;
  final double height;

  @override
  State<AutoSwipeRoomGallery> createState() => _AutoSwipeRoomGalleryState();
}

class _AutoSwipeRoomGalleryState extends State<AutoSwipeRoomGallery> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _startAutoSwipe();
  }

  @override
  void didUpdateWidget(covariant AutoSwipeRoomGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.images != widget.images) {
      _index = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) _controller.jumpToPage(0);
      });
      _startAutoSwipe();
    }
  }

  void _startAutoSwipe() {
    _timer?.cancel();
    if (widget.images.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % widget.images.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  Future<void> _openViewer() async {
    if (widget.images.isEmpty) return;
    _timer?.cancel();
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (dialogContext) => _RoomImageViewer(
        images: widget.images,
        initialIndex: _index,
      ),
    );
    if (mounted) _startAutoSwipe();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Center(child: Icon(Icons.hotel_rounded, size: 58)),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final height = (constraints.maxWidth * 9 / 16)
            .clamp(190.0, 340.0)
            .toDouble();
        return SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _controller,
                itemCount: widget.images.length,
                onPageChanged: (value) => setState(() => _index = value),
                itemBuilder: (context, index) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _openViewer,
                  child: Image.network(
                    widget.images[index],
                    fit: BoxFit.cover,
                    width: double.infinity,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, __, ___) => ColoredBox(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Center(
                        child: Icon(Icons.broken_image_outlined, size: 42),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Material(
                  color: Colors.black.withValues(alpha: .58),
                  borderRadius: BorderRadius.circular(24),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.open_in_full, color: Colors.white, size: 15),
                        SizedBox(width: 6),
                        Text('View photos', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .62),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.images.length} photos',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (widget.images.length > 1)
                Positioned(
                  right: 12,
                  bottom: 14,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      widget.images.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(left: 4),
                        width: i == _index ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: i == _index ? 1 : .55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RoomImageViewer extends StatefulWidget {
  const _RoomImageViewer({required this.images, required this.initialIndex});

  final List<String> images;
  final int initialIndex;

  @override
  State<_RoomImageViewer> createState() => _RoomImageViewerState();
}

class _RoomImageViewerState extends State<_RoomImageViewer> {
  late final PageController _pageController;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.images.length - 1).toInt();
    _pageController = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.images.length,
              onPageChanged: (value) => setState(() => _index = value),
              itemBuilder: (context, index) => Center(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Image.network(
                    widget.images[index],
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(Icons.broken_image_outlined, color: Colors.white70, size: 56),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton.filledTonal(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                tooltip: 'Close photos',
              ),
            ),
            Positioned(
              top: 18,
              right: 18,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Text('${_index + 1} / ${widget.images.length}', style: const TextStyle(color: Colors.white)),
                ),
              ),
            ),
            if (widget.images.length > 1) ...[
              Positioned(
                left: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: IconButton.filledTonal(
                    onPressed: _index == 0 ? null : () => _pageController.previousPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                    icon: const Icon(Icons.chevron_left, size: 32),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: IconButton.filledTonal(
                    onPressed: _index == widget.images.length - 1 ? null : () => _pageController.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                    icon: const Icon(Icons.chevron_right, size: 32),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HotelBookingResult {
  const _HotelBookingResult(this.reservation, this.primaryPhone,
      this.documentWarnings);

  final HotelReservation reservation;
  final String primaryPhone;
  final List<String> documentWarnings;
}

class _GuestDraft {
  _GuestDraft({this.primary = false});

  final bool primary;
  final name = TextEditingController();
  final phone = TextEditingController();
  String documentType = 'AADHAAR';
  PlatformFile? document;

  void dispose() {
    name.dispose();
    phone.dispose();
  }
}

class _HotelBookingFormSheet extends ConsumerStatefulWidget {
  const _HotelBookingFormSheet(
      {required this.businessSlug, required this.room, required this.checkIn, required this.checkOut, required this.settings, this.onConflict});

  final String businessSlug;
  final HotelRoomType room;
  final DateTime checkIn, checkOut;
  final HotelSettings? settings;
  final Future<void> Function()? onConflict;

  @override
  ConsumerState<_HotelBookingFormSheet> createState() =>
      _HotelBookingFormSheetState();
}

class _HotelBookingFormSheetState
    extends ConsumerState<_HotelBookingFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _notes = TextEditingController();
  final List<_GuestDraft> _guests = [_GuestDraft(primary: true)];
  bool _busy = false;
  String? _error;

  String _dateString(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month
          .toString()
          .padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Future<void> _pickDocument(_GuestDraft guest) async {
    final selected = await FilePicker.platform.pickFiles(type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
        withData: true);
    if (selected == null || selected.files.isEmpty) return;
    final file = selected.files.single;
    if (file.bytes == null) {
      _message('Could not read the selected document.');
      return;
    }
    if (file.bytes!.length > 10 * 1024 * 1024) {
      _message('Each identity document must be 10 MB or smaller.');
      return;
    }
    setState(() => guest.document = file);
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)));

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_guests.length > widget.room.capacity) {
      _message('This room allows up to ${widget.room.capacity} guests.');
      return;
    }
    if (widget.settings?.requireGuestDocuments == true &&
        _guests.any((guest) => guest.document == null)) {
      _message(
          'Upload an identity document for every guest before submitting.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(hotelRepositoryProvider);
      final primaryPhone = _guests.first.phone.text.trim();
      final reservation = await repository.requestReservation(
          widget.businessSlug, {
        'roomTypeId': widget.room.id,
        'checkInDate': _dateString(widget.checkIn),
        'checkOutDate': _dateString(widget.checkOut),
        'customerNotes': _notes.text
            .trim()
            .isEmpty ? null : _notes.text.trim(),
        'guests': _guests.map((guest) =>
        {
          'name': guest.name.text.trim(),
          'phone': guest.phone.text
              .trim()
              .isEmpty ? null : guest.phone.text.trim(),
          'documentType': guest.documentType,
        }).toList(),
      });

      final warnings = <String>[];
      for (var index = 0; index < _guests.length &&
          index < reservation.guests.length; index++) {
        final file = _guests[index].document;
        if (file?.bytes == null) continue;
        try {
          await repository.uploadGuestDocument(
            slug: widget.businessSlug,
            reservationId: reservation.id,
            guestId: reservation.guests[index].id,
            phone: primaryPhone,
            bytes: file!.bytes!,
            fileName: file.name,
          );
        } catch (error) {
          warnings.add('${_guests[index].name.text.trim()}: $error');
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(
          _HotelBookingResult(reservation, primaryPhone, warnings));
    } catch (error) {
      if (error is DioException && error.response?.statusCode == 409) {
        // A conflict can mean stale inventory or a database schema that has not
        // received the pending-room migration. Refresh availability, but do not
        // auto-resubmit: a retry could create a duplicate reservation.
        try {
          await widget.onConflict?.call();
        } catch (_) {
          // Keep the original booking error as the primary message.
        }
      }
      if (mounted) setState(() => _error = _bookingErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _bookingErrorMessage(Object error) {
    if (error is DioException) {
      final body = error.response?.data;
      if (body is Map && body['message'] != null) {
        return body['message'].toString();
      }
      if (error.response?.statusCode == 409) {
        return 'The booking could not be saved because the reservation conflicted with current hotel data. Availability has been refreshed; try again or contact the hotel if it continues.';
      }
      return error.message ?? 'Could not submit the booking. Please try again.';
    }
    return error.toString();
  }

  Widget _guestCard(int index, _GuestDraft guest) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.colorScheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(
              index == 0 ? 'Primary guest' : 'Guest ${index + 1}',
              style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800))),
          if (index > 0) IconButton(onPressed: _busy ? null : () =>
              setState(() => _guests.removeAt(index).dispose()),
              icon: const Icon(Icons.delete_outline_rounded))
        ]),
        TextFormField(controller: guest.name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline_rounded)),
            validator: (value) =>
            value == null || value
                .trim()
                .isEmpty ? 'Enter guest name' : null),
        const SizedBox(height: 8),
        TextFormField(controller: guest.phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: index == 0
                ? 'Mobile number (required)'
                : 'Mobile number (optional)',
                prefixIcon: const Icon(Icons.phone_outlined)),
            validator: (value) =>
            index == 0 && (value == null || value
                .trim()
                .isEmpty) ? 'Primary guest mobile is required' : value !=
                null && value
                .trim()
                .length > 30 ? 'Mobile number is too long' : null),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(value: guest.documentType,
            decoration: const InputDecoration(
                labelText: 'Identity document type'),
            items: const [
              DropdownMenuItem(value: 'AADHAAR', child: Text('Aadhaar card')),
              DropdownMenuItem(value: 'PASSPORT', child: Text('Passport')),
              DropdownMenuItem(
                  value: 'DRIVING_LICENCE', child: Text('Driving licence')),
              DropdownMenuItem(value: 'VOTER_ID', child: Text('Voter ID')),
              DropdownMenuItem(value: 'OTHER', child: Text('Other')),
            ],
            onChanged: _busy ? null : (value) {
              if (value != null) setState(() => guest.documentType = value);
            }),
        const SizedBox(height: 8),
        OutlinedButton.icon(
            onPressed: _busy ? null : () => _pickDocument(guest),
            icon: const Icon(Icons.upload_file_rounded),
            label: Text(guest.document?.name ??
                (widget.settings?.requireGuestDocuments == true
                    ? 'Upload required ID document'
                    : 'Upload ID document (optional)'))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nights = widget.checkOut
        .difference(widget.checkIn)
        .inDays;
    final estimatedTotal = widget.room.pricePerNight * nights;
    return DraggableScrollableSheet(
      initialChildSize: .92,
      minChildSize: .72,
      maxChildSize: .96,
      expand: false,
      builder: (context, scrollController) =>
          Container(
            decoration: BoxDecoration(color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28))),
            child: Column(children: [
              Padding(padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Container(width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                          color: theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(10)))),
              Padding(padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                  child: Row(children: [
                    Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Complete your booking', style: theme.textTheme
                              .titleLarge?.copyWith(fontWeight: FontWeight
                              .w900)),
                          const SizedBox(height: 3),
                          Text('Your request goes to the hotel for approval.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant))
                        ])),
                    IconButton(
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded))
                  ])),
              Expanded(child: Form(key: _formKey,
                  child: ListView(controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      children: [
                        Container(padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer
                                    .withValues(alpha: .55),
                                borderRadius: BorderRadius.circular(18)),
                            child: Row(children: [
                              ClipRRect(borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(width: 76,
                                      height: 76,
                                      child: widget.room.images.isNotEmpty
                                          ? Image.network(
                                          widget.room.images.first,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Container(color: theme.colorScheme
                                                  .surfaceContainerHighest,
                                                  child: const Icon(
                                                      Icons.hotel)))
                                          : Container(color: theme.colorScheme
                                          .surfaceContainerHighest,
                                          child: const Icon(Icons.hotel)))),
                              const SizedBox(width: 12),
                              Expanded(child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(widget.room.name,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 4),
                                    Text('${_dateString(
                                        widget.checkIn)}  →  ${_dateString(
                                        widget.checkOut)}',
                                        style: theme.textTheme.bodySmall),
                                    Text('$nights ${nights == 1
                                        ? 'night'
                                        : 'nights'} · Up to ${widget.room
                                        .capacity} guests',
                                        style: theme.textTheme.bodySmall)
                                  ])),
                              Text('₹${estimatedTotal.toStringAsFixed(0)}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w900)),
                            ])),
                        const SizedBox(height: 18),
                        Text('Guest details',
                            style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 10),
                        ...List.generate(_guests.length, (index) =>
                            _guestCard(index, _guests[index])),
                        Align(alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                                onPressed: _busy || _guests.length >= widget
                                    .room.capacity ? null : () =>
                                    setState(() => _guests.add(_GuestDraft())),
                                icon: const Icon(Icons.person_add_alt_rounded),
                                label: const Text('Add another guest'))),
                        TextFormField(controller: _notes,
                            maxLines: 3,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                                labelText: 'Special requests (optional)',
                                hintText: 'Arrival time, preferences or other notes',
                                alignLabelWithHint: true,
                                prefixIcon: Icon(Icons.edit_note_rounded))),
                        if (widget.settings?.requireGuestDocuments ==
                            true) Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                                'This hotel requires an identity document for every guest.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme
                                        .onSurfaceVariant))),
                        if (_error != null) Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(_error!, style: TextStyle(color: theme
                                .colorScheme.error))),
                      ]))),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                decoration: BoxDecoration(color: theme.colorScheme.surface,
                    border: Border(top: BorderSide(
                        color: theme.colorScheme.outlineVariant))),
                child: SafeArea(top: false,
                    child: Row(children: [
                      Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [Text('Estimated total',
                              style: theme.textTheme.labelMedium), Text(
                              '₹${estimatedTotal.toStringAsFixed(2)}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w900))
                          ])),
                      const SizedBox(width: 12),
                      Expanded(flex: 2,
                          child: FilledButton.icon(
                              onPressed: _busy ? null : _submit,
                              icon: _busy ? const SizedBox(width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)) : const Icon(Icons
                                  .send_rounded),
                              label: Text(_busy
                                  ? 'Submitting…'
                                  : 'Send booking request'),
                              style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 15),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                          15)))))
                    ])),
              ),
            ]),
          ),
    );
  }

  @override
  void dispose() {
    _notes.dispose();
    for (final guest in _guests) {
      guest.dispose();
    }
    super.dispose();
  }
}

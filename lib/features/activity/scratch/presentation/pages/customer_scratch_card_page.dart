import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scanaura_frontend/app/theme/app_colors.dart';
import 'package:dio/dio.dart';

import '../../../../../core/providers/app_providers.dart';
import '../../services/scratch_card_api_service.dart';

class CustomerScratchCardPage extends ConsumerStatefulWidget {
  final String businessId;
  final String businessName;

  const CustomerScratchCardPage({
    super.key,
    required this.businessId,
    required this.businessName,
  });

  @override
  ConsumerState<CustomerScratchCardPage> createState() =>
      _CustomerScratchCardPageState();
}

class _CustomerScratchCardPageState
    extends ConsumerState<CustomerScratchCardPage> {
  late final ScratchCardApiService _api;
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final List<Offset?> _scratchPoints = [];
  bool _loading = true;
  bool _playing = false;
  bool _enabled = false;
  bool _revealed = false;
  String _campaignName = 'Scratch & Win';
  Map<String, dynamic>? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = ScratchCardApiService(apiClient: ref.read(apiClientProvider));
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final status = await _api.getPublicStatus(widget.businessId);
      if (!mounted) return;
      setState(() {
        _enabled = status['enabled'] == true;
        _campaignName = status['name']?.toString() ?? 'Scratch & Win';
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _play() async {
    final name = _nameController.text.trim();
    final mobile = _mobileController.text.trim();
    if (name.isEmpty || mobile.isEmpty) {
      setState(() => _error = 'Enter your name and mobile number to play.');
      return;
    }
    final digits = mobile.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7 || digits.length > 15) {
      setState(() => _error = 'Enter a valid mobile number.');
      return;
    }

    setState(() {
      _playing = true;
      _error = null;
    });
    try {
      final result = await _api.play(
        businessId: widget.businessId,
        customerName: name,
        mobileNumber: mobile,
      );
      if (mounted) {
        setState(() {
          _result = result;
          _revealed = false;
          _scratchPoints.clear();
        });
      }
    }  on DioException catch (e) {
  if (!mounted) return;

  final responseData = e.response?.data;
  final serverMessage = responseData is Map
  ? (responseData['message'] ??
  responseData['error'] ??
  responseData['detail'])
      ?.toString()
      .toLowerCase() ?? ''
      : responseData?.toString().toLowerCase() ?? '';

  final alreadyRedeemed =
  serverMessage.contains('already redeemed') ||
  serverMessage.contains('already played') ||
  serverMessage.contains('already used') ||
  serverMessage.contains('24 hours') ||
  serverMessage.contains('cooldown') ||
  serverMessage.contains('play limit');

  setState(() {
  _error = alreadyRedeemed
  ? 'You have already played for this business today. You can play again after midnight IST.'
      : serverMessage.isNotEmpty
  ? responseData is Map
  ? (responseData['message'] ??
  responseData['error'] ??
  responseData['detail'])
      ?.toString() ?? 'Unable to process your request.'
      : responseData.toString()
      : 'Unable to process your request. Please try again.';
  });
  } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  void _addScratchPoint(Offset point) {
    if (_revealed) return;
    setState(() {
      _scratchPoints.add(point);
      // Require a short scratching gesture before revealing the prize.
      if (_scratchPoints.length >= 24) _revealed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final brandPrimary = colors.primary;
    final brandDark = HSLColor.fromColor(brandPrimary)
        .withLightness((HSLColor.fromColor(brandPrimary).lightness * 0.48).clamp(0.08, 0.30).toDouble())
        .toColor();
    final brandMid = Color.lerp(brandPrimary, brandDark, 0.42)!;
    final result = _result;
    final rewardName = result?['rewardName']?.toString() ?? 'Thanks for playing!';
    final couponCode = result?['couponCode']?.toString() ?? '';

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: brandDark,
      appBar: AppBar(
        title: Text(_campaignName, style: const TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Stack(
        children: [
          Positioned.fill(child: _ScratchBackdrop(primary: brandPrimary, dark: brandDark)),
          SafeArea(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Colors.white))
                : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 76, 22, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white.withOpacity(0.22)),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF120039).withOpacity(0.28), blurRadius: 32, offset: const Offset(0, 16)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 66,
                          height: 66,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(colors: [Color(0xFFFFD86B), Color(0xFFFFA51F)]),
                            boxShadow: [BoxShadow(color: const Color(0xFFFFC247).withOpacity(0.30), blurRadius: 24, spreadRadius: 2)],
                          ),
                          child: const Icon(Icons.card_giftcard_rounded, size: 32, color: Color(0xFF4A168F)),
                        ),
                        const SizedBox(height: 16),
                        Text(widget.businessName, textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, fontSize: 14)),
                        const SizedBox(height: 8),
                        Text(_campaignName, textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 30, height: 1.08, fontWeight: FontWeight.w900, letterSpacing: -0.6)),
                        const SizedBox(height: 12),
                        Text(
                          result == null
                              ? 'Your next little surprise is waiting.\nEnter your details and scratch to reveal!'
                              : 'Your surprise is ready. Scratch the card below!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withOpacity(0.78), height: 1.45, fontSize: 14),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: colors.errorContainer.withOpacity(0.95), borderRadius: BorderRadius.circular(14)),
                            child: Text(_error!, style: TextStyle(color: colors.onErrorContainer), textAlign: TextAlign.center),
                          ),
                        ],
                        if (result == null && _enabled) ...[
                          const SizedBox(height: 24),
                          _GlassTextField(controller: _nameController, label: 'Your name', icon: Icons.person_outline_rounded, capitalization: TextCapitalization.words),
                          const SizedBox(height: 12),
                          _GlassTextField(controller: _mobileController, label: 'Mobile number', icon: Icons.phone_outlined, keyboardType: TextInputType.phone),
                          const SizedBox(height: 20),
                          Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFFFFE18A), Color(0xFFFFB52E), Color(0xFFFFD15C)]),
                              borderRadius: BorderRadius.circular(17),
                              boxShadow: [BoxShadow(color: const Color(0xFFFFB52E).withOpacity(0.25), blurRadius: 18, offset: const Offset(0, 7))],
                            ),
                            child: FilledButton.icon(
                              onPressed: _playing ? null : _play,
                              icon: _playing
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                                  : const Icon(Icons.auto_awesome_rounded, color: AppColors.primary),
                              label: Text(_playing ? 'Preparing your card…' : 'GET MY SCRATCH CARD', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900, letterSpacing: 0.4)),
                              style: FilledButton.styleFrom(backgroundColor: Colors.transparent, disabledBackgroundColor: Colors.transparent, foregroundColor: const Color(0xFF004D3B), padding: const EdgeInsets.symmetric(vertical: 17), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)), elevation: 0),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('One play every 24 hours', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withOpacity(0.58), fontSize: 12)),
                        ] else if (result != null) ...[
                          const SizedBox(height: 26),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.easeOutBack,
                            height: 250,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(color: const Color(0xFFFFD45F), width: 4),
                              boxShadow: [BoxShadow(color: const Color(0xFFFFC43D).withOpacity(0.25), blurRadius: 22, spreadRadius: 1)],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(23),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(brandPrimary, Colors.white, 0.82)!, Color.lerp(brandPrimary, Colors.white, 0.58)!, Color.lerp(brandPrimary, Colors.white, 0.32)!])),
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.workspace_premium_rounded, size: 44, color: brandDark),
                                        const SizedBox(height: 10),
                                        Text('YOU WON', style: TextStyle(color: brandDark, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 3)),
                                        const SizedBox(height: 8),
                                        Text(rewardName, textAlign: TextAlign.center, style: TextStyle(color: brandDark, fontSize: 25, height: 1.1, fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                  ),
                                  if (!_revealed)
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onPanStart: (details) => _addScratchPoint(details.localPosition),
                                      onPanUpdate: (details) => _addScratchPoint(details.localPosition),
                                      onPanEnd: (_) => setState(() => _scratchPoints.add(null)),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          CustomPaint(painter: _ScratchPainter(points: List<Offset?>.of(_scratchPoints), primary: brandPrimary, dark: brandDark)),
                                          IgnorePointer(
                                            child: Center(
                                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                                Container(
                                                  width: 58, height: 58,
                                                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), shape: BoxShape.circle, border: Border.all(color: Colors.white.withOpacity(0.55))),
                                                  child: const Icon(Icons.touch_app_rounded, color: Colors.white, size: 32),
                                                ),
                                                const SizedBox(height: 12),
                                                const Text('SCRATCH TO REVEAL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.4, fontSize: 12)),
                                                const SizedBox(height: 5),
                                                Text('Rub across the card', style: TextStyle(color: Colors.white.withOpacity(0.78), fontSize: 12)),
                                              ]),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (!_revealed) ...[
                            const SizedBox(height: 12),
                            Text('Keep scratching to uncover your surprise ✨', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withOpacity(0.78), fontSize: 13)),
                          ],
                          if (_revealed && couponCode.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withOpacity(0.20))),
                              child: Column(children: [
                                const Text('YOUR REWARD CODE', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.8)),
                                const SizedBox(height: 8),
                                SelectableText(couponCode, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD66B), fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                                const SizedBox(height: 10),
                                const Text('Show your name, mobile number and code to the business. No QR scan needed.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.4, fontSize: 12)),
                              ]),
                            ),
                          ],
                        ] else ...[
                          const SizedBox(height: 18),
                          const Text('Scratch Card is not available right now.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScratchPainter extends CustomPainter {
  final List<Offset?> points;
  final Color primary;
  final Color dark;

  const _ScratchPainter({
    required this.points,
    required this.primary,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint());

    // ScanAura theme-driven foil: primary -> mid tone -> primary dark.
    final background = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(primary, Colors.white, 0.18)!,
          primary,
          Color.lerp(primary, dark, 0.45)!,
          dark,
        ],
        stops: const [0.0, 0.34, 0.72, 1.0],
      ).createShader(bounds);
    canvas.drawRect(bounds, background);

    // Soft glass sheen across the foil.
    final sheen = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withOpacity(0.28),
          Colors.white.withOpacity(0.05),
          Colors.black.withOpacity(0.13),
        ],
      ).createShader(bounds);
    canvas.drawRect(bounds, sheen);

    // Fine diagonal foil lines add texture without distracting from the prize.
    final linePaint = Paint()
      ..color = Colors.white.withOpacity(0.10)
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width + size.height; x += 18) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), linePaint);
    }

    // Erase the foil wherever the customer scratches.
    final scratchPaint = Paint()
      ..color = Colors.transparent
      ..blendMode = BlendMode.clear
      ..strokeWidth = 38
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < points.length - 1; i++) {
      final start = points[i];
      final end = points[i + 1];
      if (start != null && end != null) {
        canvas.drawLine(start, end, scratchPaint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScratchPainter oldDelegate) =>
      oldDelegate.points != points ||
          oldDelegate.primary != primary ||
          oldDelegate.dark != dark;
}

class _ScratchBackdrop extends StatelessWidget {
  final Color primary;
  final Color dark;

  const _ScratchBackdrop({required this.primary, required this.dark});

  @override
  Widget build(BuildContext context) {
    final mid = Color.lerp(primary, dark, 0.48)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(primary, Colors.white, 0.16)!,
            primary,
            mid,
            dark,
          ],
          stops: const [0.0, 0.32, 0.68, 1.0],
        ),
      ),
      child: CustomPaint(
        painter: _GlowOrbsPainter(primary: primary),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _GlowOrbsPainter extends CustomPainter {
  final Color primary;
  const _GlowOrbsPainter({required this.primary});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 46);
    paint.color = const Color(0xFFFFD56A).withOpacity(0.13);
    canvas.drawCircle(Offset(size.width * 0.10, size.height * 0.18), size.width * 0.30, paint);
    paint.color = Color.lerp(primary, Colors.white, 0.55)!.withOpacity(0.22);
    canvas.drawCircle(Offset(size.width * 0.92, size.height * 0.43), size.width * 0.35, paint);
    paint.color = Colors.white.withOpacity(0.08);
    canvas.drawCircle(Offset(size.width * 0.18, size.height * 0.80), size.width * 0.24, paint);
  }

  @override
  bool shouldRepaint(covariant _GlowOrbsPainter oldDelegate) =>
      oldDelegate.primary != primary;
}

class _GlassTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;

  const _GlassTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.capitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      maxLength: label == 'Your name' ? 120 : 20,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        counterText: '',
        prefixIcon: Icon(icon, color: Colors.white70),
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withOpacity(0.72)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withOpacity(0.20))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFFFD56A), width: 1.5)),
      ),
    );
  }
}
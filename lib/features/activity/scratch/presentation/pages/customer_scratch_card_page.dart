import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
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
    final result = _result;
    final rewardName = result?['rewardName']?.toString() ?? 'Thanks for playing!';
    final couponCode = result?['couponCode']?.toString() ?? '';

    return Scaffold(
      appBar: AppBar(title: Text(_campaignName)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Icon(Icons.card_giftcard_rounded,
                              size: 54, color: colors.primary),
                          const SizedBox(height: 12),
                          Text(widget.businessName,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(_campaignName,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w900)),
                          const SizedBox(height: 10),
                          Text(
                            'Enter your name and mobile number. You can play once every 24 hours.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            Text(_error!,
                                style: TextStyle(color: colors.error),
                                textAlign: TextAlign.center),
                          ],
                          if (result == null && _enabled) ...[
                            const SizedBox(height: 22),
                            TextField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              maxLength: 120,
                              decoration: const InputDecoration(
                                labelText: 'Your name',
                                border: OutlineInputBorder(),
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _mobileController,
                              keyboardType: TextInputType.phone,
                              maxLength: 20,
                              decoration: const InputDecoration(
                                labelText: 'Mobile number',
                                border: OutlineInputBorder(),
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton(
                              onPressed: _playing ? null : _play,
                              child: Text(_playing ? 'Preparing your card...' : 'Get My Scratch Card'),
                            ),
                          ] else if (result != null) ...[
                            const SizedBox(height: 22),
                            AnimatedScale(
                              scale: _revealed ? 1 : 0.98,
                              duration: const Duration(milliseconds: 260),
                              child: Container(
                                height: 190,
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: colors.outlineVariant),
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.celebration_rounded,
                                              size: 36, color: colors.primary),
                                          const SizedBox(height: 8),
                                          Text('YOU WON',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelLarge
                                                  ?.copyWith(letterSpacing: 2, fontWeight: FontWeight.w900)),
                                          const SizedBox(height: 6),
                                          Text(rewardName,
                                              textAlign: TextAlign.center,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge
                                                  ?.copyWith(fontWeight: FontWeight.w900)),
                                        ],
                                      ),
                                    ),
                                    if (!_revealed)
                                      GestureDetector(
                                        onPanStart: (details) =>
                                            _addScratchPoint(details.localPosition),
                                        onPanUpdate: (details) =>
                                            _addScratchPoint(details.localPosition),
                                        onPanEnd: (_) => setState(() => _scratchPoints.add(null)),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            CustomPaint(
                                              painter: _ScratchPainter(
                                                points: List<Offset?>.of(_scratchPoints),
                                                baseColor: colors.outlineVariant,
                                              ),
                                            ),
                                            IgnorePointer(
                                              child: Center(
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.touch_app_rounded,
                                                        size: 34, color: colors.onSurfaceVariant),
                                                    const SizedBox(height: 6),
                                                    Text('SCRATCH TO REVEAL',
                                                        style: TextStyle(
                                                          color: colors.onSurface,
                                                          fontWeight: FontWeight.w900,
                                                          letterSpacing: 1.2,
                                                        )),
                                                  ],
                                                ),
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
                              const SizedBox(height: 8),
                              Text('Rub your finger across the card to reveal your reward.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: colors.onSurfaceVariant)),
                            ],
                            if (_revealed && couponCode.isNotEmpty) ...[
                              const SizedBox(height: 18),
                              const Text('Your reward code', textAlign: TextAlign.center),
                              SelectableText(couponCode,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                  )),
                              const SizedBox(height: 8),
                              const Text(
                                'Show your name, mobile number and reward code to the business. No QR scan is needed.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ] else ...[
                            const SizedBox(height: 18),
                            const Text('Scratch Card is not available right now.',
                                textAlign: TextAlign.center),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _ScratchPainter extends CustomPainter {
  final List<Offset?> points;
  final Color baseColor;

  const _ScratchPainter({required this.points, required this.baseColor});

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint());
    final background = Paint()..color = baseColor;
    canvas.drawRect(bounds, background);

    final scratchPaint = Paint()
      ..color = Colors.transparent
      ..blendMode = BlendMode.clear
      ..strokeWidth = 34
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
      oldDelegate.points != points || oldDelegate.baseColor != baseColor;
}

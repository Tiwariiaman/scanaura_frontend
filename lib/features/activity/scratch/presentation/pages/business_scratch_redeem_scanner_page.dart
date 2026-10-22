import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../../core/providers/app_providers.dart';
import '../../services/scratch_card_api_service.dart';

class BusinessScratchRedeemScannerPage extends ConsumerStatefulWidget {
  const BusinessScratchRedeemScannerPage({super.key});

  @override
  ConsumerState<BusinessScratchRedeemScannerPage> createState() => _BusinessScratchRedeemScannerPageState();
}

class _BusinessScratchRedeemScannerPageState extends ConsumerState<BusinessScratchRedeemScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _processing = false;
  String? _message;
  bool _success = false;
  late final ScratchCardApiService _api;

  @override
  void initState() {
    super.initState();
    _api = ScratchCardApiService(apiClient: ref.read(apiClientProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final value = capture.barcodes
        .map((barcode) => barcode.rawValue?.trim() ?? '')
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    if (value.isEmpty) return;

    setState(() {
      _processing = true;
      _message = null;
    });
    try {
      final result = await _api.redeem(value);
      if (!mounted) return;
      setState(() {
        _success = true;
        _message = result['message']?.toString() ?? 'Coupon redeemed successfully.';
      });
      await _controller.stop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _success = false;
        _message = e.toString().replaceFirst('Exception: ', '');
      });
      await _controller.stop();
    }
  }

  Future<void> _scanAgain() async {
    setState(() {
      _processing = false;
      _message = null;
      _success = false;
    });
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Redeem Scratch Coupon')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(controller: _controller, onDetect: _onDetect),
                Center(
                  child: Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_message != null) ...[
                  Text(_message!, textAlign: TextAlign.center,
                      style: TextStyle(color: _success ? colors.primary : colors.error, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                ] else
                  const Text('Scan the coupon QR shown by the customer.', textAlign: TextAlign.center),
                const SizedBox(height: 10),
                if (_message != null)
                  FilledButton(onPressed: _scanAgain, child: const Text('Scan another coupon')),
                if (_processing && _message == null)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/providers/app_providers.dart';
import '../../public_menu/data/public_repository.dart';
import '../data/operations_repository.dart';

class CustomerServiceExplorerScreen extends ConsumerStatefulWidget {
  const CustomerServiceExplorerScreen({required this.qrCode, super.key});
  final String qrCode;

  @override ConsumerState<CustomerServiceExplorerScreen> createState() => _CustomerServiceExplorerScreenState();
}

class _CustomerServiceExplorerScreenState extends ConsumerState<CustomerServiceExplorerScreen> {
  late final OperationsRepository repo;
  late Future<List<dynamic>> services;
  late Future<List<dynamic>> packages;
  String? whatsapp;
  @override void initState() { super.initState(); repo = OperationsRepository(ref.read(apiClientProvider)); services = repo.publicServices(widget.qrCode); packages = repo.publicServicePackages(widget.qrCode); _loadWhatsApp(); }
  Future<void> _loadWhatsApp() async {
    try {
      final landing = await ref.read(publicRepositoryProvider).getLandingPage(widget.qrCode);
      if (mounted) setState(() => whatsapp = landing.whatsapp);
    } catch (_) {
      if (mounted) setState(() => whatsapp = null);
    }
  }
  Future<void> _openWhatsApp() async {
    final number = (whatsapp ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (number.isEmpty) return;
    final uri = Uri.parse('https://wa.me/$number?text=Hi, I would like to enquire about your services.');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  Widget _serviceCard(Map<String, dynamic> item) {
    final name = item['name']?.toString() ?? 'Service';
    final price = item['effectivePrice'] ?? item['offerPrice'] ?? item['originalPrice'];
    final duration = item['durationMinutes']?.toString();
    return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: Theme.of(context).textTheme.titleMedium),
      if ((item['description'] ?? '').toString().isNotEmpty) Text(item['description'].toString()),
      const SizedBox(height: 6),
      Text('₹${price ?? 'Contact business'}${duration == null ? '' : ' · $duration min'}'),
      TextButton.icon(onPressed: _openWhatsApp, icon: const Icon(Icons.chat), label: const Text('Enquire on WhatsApp')),
    ])));
  }
  Widget _packageCard(Map<String, dynamic> item) {
    final name = item['name']?.toString() ?? 'Service combo';
    final names = (item['serviceNames'] as List? ?? []).map((e) => e.toString()).toList();
    final price = item['effectivePrice'] ?? item['offerPrice'] ?? item['originalPrice'];
    final duration = item['durationMinutes']?.toString();
    return Card(color: Theme.of(context).colorScheme.surfaceContainerLow, child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: Theme.of(context).textTheme.titleMedium),
      if (names.isNotEmpty) Text(names.join(' + ')),
      Text('₹${price ?? 'Contact business'}${duration == null ? '' : ' · $duration min'}'),
      TextButton.icon(onPressed: _openWhatsApp, icon: const Icon(Icons.chat), label: const Text('Enquire on WhatsApp')),
    ])));
  }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Explore services')), body: ListView(padding: const EdgeInsets.all(16), children: [
    Text('Services', style: Theme.of(context).textTheme.titleLarge),
    FutureBuilder<List<dynamic>>(future: services, builder: (context, snapshot) { if (snapshot.hasError) return Text('Unable to load services: ${snapshot.error}'); if (!snapshot.hasData) return const LinearProgressIndicator(); if (snapshot.data!.isEmpty) return const Text('No services available.'); return Column(children: snapshot.data!.whereType<Map>().map((e) => _serviceCard(Map<String,dynamic>.from(e))).toList()); }),
    const SizedBox(height: 20), Text('Combos & Packages', style: Theme.of(context).textTheme.titleLarge),
    FutureBuilder<List<dynamic>>(future: packages, builder: (context, snapshot) { if (snapshot.hasError) return Text('Unable to load packages: ${snapshot.error}'); if (!snapshot.hasData) return const LinearProgressIndicator(); if (snapshot.data!.isEmpty) return const Text('No packages available.'); return Column(children: snapshot.data!.whereType<Map>().map((e) => _packageCard(Map<String,dynamic>.from(e))).toList()); }),
  ]));
}

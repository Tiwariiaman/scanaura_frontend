import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_providers.dart';
import '../data/payment_settings.dart';

class PaymentSettingsScreen extends ConsumerStatefulWidget {
  const PaymentSettingsScreen({super.key});
  @override ConsumerState<PaymentSettingsScreen> createState() => _PaymentSettingsScreenState();
}

class _PaymentSettingsScreenState extends ConsumerState<PaymentSettingsScreen> {
  PaymentSettings? settings;
  bool loading = true;
  bool saving = false;
  String? error;
  final merchantIdController = TextEditingController();
  final merchantKeyController = TextEditingController();
  final webhookSecretController = TextEditingController();
  Map<String, dynamic> gatewayStatus = const {};
  bool savingGateway = false;
  bool obscureMerchantKey = true;
  bool obscureWebhookSecret = true;

  @override void initState() { super.initState(); _load(); }
  @override void dispose() { merchantIdController.dispose(); merchantKeyController.dispose(); webhookSecretController.dispose(); super.dispose(); }
  Future<void> _load() async {
    try {
      final repo = ref.read(paymentSettingsRepositoryProvider);
      final values = await Future.wait([repo.getSettings(), repo.getUpiGatewayStatus()]);
      if (mounted) setState(() { settings = values[0] as PaymentSettings; gatewayStatus = values[1] as Map<String, dynamic>; loading = false; });
    } catch (e) { if (mounted) setState(() { error = e.toString(); loading = false; }); }
  }
  void _toggle(int index, bool enabled) {
    final current = settings!;
    final rows = [...current.options];
    final old = rows[index];
    rows[index] = PaymentOption(fulfilmentType: old.fulfilmentType, paymentMethod: old.paymentMethod, enabled: enabled, available: old.available, unavailableReason: old.unavailableReason);
    setState(() => settings = PaymentSettings(options: rows, onlineGatewayConfigured: current.onlineGatewayConfigured));
  }
  Future<void> _save() async {
    if (settings == null) return;
    setState(() => saving = true);
    try { final value = await ref.read(paymentSettingsRepositoryProvider).saveSettings(settings!); if (mounted) setState(() { settings = value; saving = false; });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment settings saved.')));
    } catch (e) { if (mounted) setState(() { saving = false; error = e.toString(); }); }
  }
  Future<void> _saveGateway() async {
    if (merchantIdController.text.trim().isEmpty || merchantKeyController.text.trim().length < 20 || webhookSecretController.text.trim().length < 20) {
      setState(() => error = 'Enter the merchant ID, API key and webhook secret. Keys must contain at least 20 characters.');
      return;
    }
    setState(() { savingGateway = true; error = null; });
    try {
      final status = await ref.read(paymentSettingsRepositoryProvider).saveUpiGatewayCredentials(
        merchantId: merchantIdController.text, merchantApiKey: merchantKeyController.text, webhookSecret: webhookSecretController.text,
      );
      final refreshed = await ref.read(paymentSettingsRepositoryProvider).getSettings();
      if (!mounted) return;
      setState(() { gatewayStatus = status; settings = refreshed; savingGateway = false; merchantKeyController.clear(); webhookSecretController.clear(); });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Business UPI merchant credentials saved securely.')));
    } catch (e) { if (mounted) setState(() { savingGateway = false; error = e.toString(); }); }
  }

  String _title(String value) => value.replaceAll('_', ' ').toLowerCase().split(' ').map((e) => e.isEmpty ? e : '${e[0].toUpperCase()}${e.substring(1)}').join(' ');
  @override Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (settings == null) return Scaffold(appBar: AppBar(title: const Text('Payment settings')), body: Center(child: Text(error ?? 'Unable to load settings.')));
    final grouped = <String, List<MapEntry<int, PaymentOption>>>{};
    for (var i = 0; i < settings!.options.length; i++) { final option = settings!.options[i]; grouped.putIfAbsent(option.fulfilmentType, () => []).add(MapEntry(i, option)); }
    return Scaffold(appBar: AppBar(title: const Text('Payment settings'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (settings!.options.isNotEmpty) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.account_balance_rounded), const SizedBox(width: 10), Expanded(child: Text('Connect your UPI merchant account', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            Chip(label: Text(gatewayStatus['configured'] == true ? 'Connected' : 'Not connected'), avatar: Icon(gatewayStatus['configured'] == true ? Icons.check_circle : Icons.link_off, size: 16)),
          ]),
          const SizedBox(height: 6),
          if (gatewayStatus['merchantIdMasked'] != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text("Connected merchant: ${gatewayStatus['merchantIdMasked']}", style: Theme.of(context).textTheme.bodySmall)),
          const Text("Use this business's own YouPI merchant account. Do not enter another business's credentials or a shared platform key.", style: TextStyle(height: 1.35)),
          const SizedBox(height: 12),
          TextField(controller: merchantIdController, decoration: const InputDecoration(labelText: 'YouPI Merchant ID', border: OutlineInputBorder(), hintText: 'Merchant UUID')),
          const SizedBox(height: 10),
          TextField(controller: merchantKeyController, obscureText: obscureMerchantKey, decoration: InputDecoration(labelText: 'Merchant API key', border: const OutlineInputBorder(), suffixIcon: IconButton(icon: Icon(obscureMerchantKey ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => obscureMerchantKey = !obscureMerchantKey)))) ,
          const SizedBox(height: 10),
          TextField(controller: webhookSecretController, obscureText: obscureWebhookSecret, decoration: InputDecoration(labelText: 'Webhook signing secret', border: const OutlineInputBorder(), suffixIcon: IconButton(icon: Icon(obscureWebhookSecret ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => obscureWebhookSecret = !obscureWebhookSecret)))),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: savingGateway ? null : _saveGateway, icon: savingGateway ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_outline), label: const Text('Save merchant credentials')),
          const SizedBox(height: 8),
          Text('Credentials are encrypted at rest and never returned to the app after saving. Ask ScanAura platform support to configure the gateway endpoint. The YouPI webhook URL must be configured as your ScanAura API /api/public/payment-webhooks/youpi endpoint.', style: Theme.of(context).textTheme.bodySmall),
        ]))),
        if (settings!.options.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('This business type does not use ScanAura product checkout. Services use appointments and queue management; other businesses use WhatsApp enquiries and ordering.')))
        else ...[
          const Text('Choose which payment methods customers can use for each fulfilment option. Online payment is enabled by default where supported.', style: TextStyle(height: 1.4)),
          const SizedBox(height: 12),
          if (!settings!.onlineGatewayConfigured) Card(color: Theme.of(context).colorScheme.tertiaryContainer, child: const Padding(padding: EdgeInsets.all(12), child: Text('Online payment remains unavailable until this business has connected its own merchant account and the ScanAura platform gateway endpoint is configured.'))),
        ],
        ...grouped.entries.map((group) => Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_title(group.key), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          ...group.value.map((entry) { final option = entry.value; return SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(_title(option.paymentMethod)), subtitle: option.unavailableReason == null ? null : Text(option.unavailableReason!), value: option.enabled, onChanged: (value) => _toggle(entry.key, value)); }),
        ])))),
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 12),
        if (settings!.options.isNotEmpty) FilledButton(onPressed: saving ? null : _save, child: saving ? const CircularProgressIndicator() : const Text('Save payment settings')),
      ]));
  }
}

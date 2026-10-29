import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/app_providers.dart';
import '../../data/admin_repository.dart';
import '../../data/model/referral_partner_response.dart';

class AdminReferralPartnersScreen extends ConsumerStatefulWidget {
  const AdminReferralPartnersScreen({super.key});
  @override
  ConsumerState<AdminReferralPartnersScreen> createState() => _AdminReferralPartnersScreenState();
}

class _AdminReferralPartnersScreenState extends ConsumerState<AdminReferralPartnersScreen> {
  late Future<List<ReferralPartnerResponse>> _partners;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;
  AdminRepository get _repository => ref.read(adminRepositoryProvider);
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() => _partners = _repository.getReferralPartners();
  @override
  void dispose() { _name.dispose(); _phone.dispose(); super.dispose(); }

  Future<void> _create() async {
    if (_name.text.trim().length < 2 || !RegExp(r'^[6-9]\d{9}$').hasMatch(_phone.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a partner name and valid 10-digit Indian phone number.'))); return;
    }
    setState(() => _saving = true);
    try {
      final partner = await _repository.createReferralPartner(name: _name.text, phone: _phone.text);
      if (!mounted) return;
      _name.clear(); _phone.clear();
      setState(_reload);
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: const Text('Referral partner created'),
        content: SelectableText('Partner: ${partner.name}\nPIN: ${partner.pin}\n\nThis PIN can register unlimited businesses. Save and share it securely.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _toggle(ReferralPartnerResponse partner) async {
    try { await _repository.setReferralPartnerActive(partner.id, !partner.active); if (mounted) setState(_reload); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Referral Partners')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Create referral partner', style: Theme.of(context).textTheme.titleMedium), const SizedBox(height: 12),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Partner name')),
        const SizedBox(height: 8), TextField(controller: _phone, keyboardType: TextInputType.phone, maxLength: 10, decoration: const InputDecoration(labelText: 'Phone number', counterText: '')),
        const SizedBox(height: 12), FilledButton(onPressed: _saving ? null : _create, child: Text(_saving ? 'Creating…' : 'Create partner & generate PIN')),
        const SizedBox(height: 6), const Text('PIN format: SA + 4 random digits. One PIN can register unlimited businesses.'),
      ]))), const SizedBox(height: 12),
      Text('Existing partners', style: Theme.of(context).textTheme.titleMedium),
      FutureBuilder<List<ReferralPartnerResponse>>(future: _partners, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
        if (snapshot.hasError) return ListTile(title: const Text('Could not load partners'), subtitle: Text(snapshot.error.toString()), trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(_reload)));
        final list = snapshot.data ?? const <ReferralPartnerResponse>[];
        if (list.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Text('No referral partners yet.'));
        return Column(children: list.map((p) => Card(child: ListTile(
          title: Text(p.name), subtitle: Text('${p.phone} • PIN ${p.pin}\n${p.businessCount} businesses • ${p.active ? 'Active' : 'Inactive'}'), isThreeLine: true,
          trailing: Switch(value: p.active, onChanged: (_) => _toggle(p)),
          onLongPress: () => showDialog<void>(context: context, builder: (context) => AlertDialog(title: Text(p.name), content: SelectableText(p.pin), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))])),
        ))).toList());
      }),
    ]),
  );
}

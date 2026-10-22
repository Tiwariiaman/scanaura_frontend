import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/providers/app_providers.dart';
import '../../services/scratch_card_api_service.dart';

class BusinessScratchCardPage extends ConsumerStatefulWidget {
  const BusinessScratchCardPage({super.key});

  @override
  ConsumerState<BusinessScratchCardPage> createState() => _BusinessScratchCardPageState();
}

class _BusinessScratchCardPageState extends ConsumerState<BusinessScratchCardPage> {
  late final ScratchCardApiService _api;
  final _nameController = TextEditingController(text: 'Scratch & Win');
  final _rewardController = TextEditingController();
  final List<String> _rewards = [];
  List<Map<String, dynamic>> _plays = [];
  bool _enabled = false;
  bool _loading = true;
  bool _saving = false;
  String? _redeemingId;

  @override
  void initState() {
    super.initState();
    _api = ScratchCardApiService(apiClient: ref.read(apiClientProvider));
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _rewardController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([_api.getSettings(), _api.getPlays()]);
      if (!mounted) return;
      final settings = results[0] as Map<String, dynamic>;
      final rewards = settings['rewards'];
      setState(() {
        _nameController.text = settings['name']?.toString() ?? 'Scratch & Win';
        _enabled = settings['enabled'] == true;
        _rewards
          ..clear()
          ..addAll(rewards is List ? rewards.map((e) => e.toString()) : const <String>[]);
        _plays = (results[1] as List<Map<String, dynamic>>);
      });
    } catch (e) {
      if (mounted) _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_nameController.text.trim().isEmpty) {
      _message('Enter a Scratch Card name.', error: true);
      return;
    }
    if (_rewards.isEmpty && _enabled) {
      _message('Add at least one reward before enabling Scratch Card.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await _api.saveSettings(
        name: _nameController.text,
        enabled: _enabled,
        rewards: _rewards,
      );
      if (!mounted) return;
      setState(() {
        _nameController.text = saved['name']?.toString() ?? _nameController.text;
        _enabled = saved['enabled'] == true;
      });
      _message('Scratch Card settings saved.');
      await _load();
    } catch (e) {
      if (mounted) _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _addReward() {
    final value = _rewardController.text.trim();
    if (value.isEmpty) return;
    if (_rewards.length >= 6) {
      _message('You can add up to 6 rewards.', error: true);
      return;
    }
    if (_rewards.any((reward) => reward.toLowerCase() == value.toLowerCase())) {
      _message('That reward is already added.', error: true);
      return;
    }
    setState(() {
      _rewards.add(value);
      _rewardController.clear();
    });
  }


  Future<void> _redeem(Map<String, dynamic> play) async {
    final playId = play['id']?.toString() ?? '';
    if (playId.isEmpty) {
      _message('This entry has no play ID. Refresh the reports and try again.', error: true);
      return;
    }
    final customer = play['customerName']?.toString() ?? 'this customer';
    final reward = play['rewardName']?.toString() ?? 'reward';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm redemption'),
        content: Text('Mark "$reward" as redeemed for $customer? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _redeemingId = playId);
    try {
      await _api.redeem(playId);
      if (!mounted) return;
      _message('Reward marked as redeemed.');
      await _load();
    } catch (e) {
      if (mounted) _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _redeemingId = null);
    }
  }

  void _message(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message.replaceFirst('Exception: ', '')),
        backgroundColor: error ? Theme.of(context).colorScheme.error : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Scratch Card')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text('Let customers scratch and win a reward',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text('Keep it simple: add up to 6 reward names, then turn the campaign on. Each mobile number can play a ScanAura Scratch Card once every 24 hours.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
                const SizedBox(height: 22),
                TextField(
                  controller: _nameController,
                  maxLength: 150,
                  decoration: const InputDecoration(labelText: 'Campaign name', border: OutlineInputBorder()),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable Scratch Card'),
                  subtitle: const Text('Customers can play from your public ScanAura page.'),
                  value: _enabled,
                  onChanged: (value) => setState(() => _enabled = value),
                ),
                const SizedBox(height: 12),
                Text('Rewards (${_rewards.length}/6)', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _rewardController,
                        maxLength: 150,
                        decoration: const InputDecoration(labelText: 'Reward name', hintText: 'e.g. 10% off next order', border: OutlineInputBorder(), counterText: ''),
                        onSubmitted: (_) => _addReward(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _addReward,
                      icon: const Icon(Icons.add_rounded),
                      tooltip: 'Add reward',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_rewards.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('No rewards added yet.'),
                  ),
                ..._rewards.asMap().entries.map((entry) => Card(
                  child: ListTile(
                    leading: CircleAvatar(child: Text('${entry.key + 1}')),
                    title: Text(entry.value),
                    trailing: IconButton(
                      tooltip: 'Remove reward',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => setState(() => _rewards.removeAt(entry.key)),
                    ),
                  ),
                )),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_rounded),
                  label: Text(_saving ? 'Saving...' : 'Save Scratch Card'),
                ),
                const SizedBox(height: 28),
                Text('Recent plays', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (_plays.isEmpty)
                  Text('No Scratch Card plays yet.', style: TextStyle(color: colors.onSurfaceVariant)),
                ..._plays.map((play) {
                  final playId = play['id']?.toString() ?? '';
                  final status = play['status']?.toString() ?? 'WON';
                  final isRedeemed = status == 'REDEEMED';
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: Icon(
                          isRedeemed ? Icons.check_circle_rounded : Icons.card_giftcard_rounded,
                          color: isRedeemed ? colors.primary : null,
                        ),
                        title: Text(play['customerName']?.toString() ?? 'Customer'),
                        subtitle: Text(
                          '${play['mobileNumber'] ?? ''}\n${play['rewardName'] ?? 'Reward'} • $status\nCode: ${play['couponCode'] ?? '—'}',
                        ),
                        isThreeLine: true,
                        trailing: isRedeemed
                            ? const Chip(label: Text('Redeemed'))
                            : IconButton.filledTonal(
                                tooltip: 'Mark reward as redeemed',
                                onPressed: playId.isEmpty || _redeemingId != null
                                    ? null
                                    : () => _redeem(play),
                                icon: _redeemingId == playId
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.check_rounded),
                              ),
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

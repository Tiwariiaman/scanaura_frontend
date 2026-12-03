
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../data/operations_repository.dart';

class CustomerQueueScreen extends ConsumerStatefulWidget {
  const CustomerQueueScreen({
    required this.qrCode,
    this.initialServiceLabel,
    super.key,
  });

  final String qrCode;
  final String? initialServiceLabel;

  @override
  ConsumerState<CustomerQueueScreen> createState() =>
      _CustomerQueueScreenState();
}

class _CustomerQueueScreenState
    extends ConsumerState<CustomerQueueScreen> {
  late final OperationsRepository repo;

  final TextEditingController name = TextEditingController();
  final TextEditingController phone = TextEditingController();
  final TextEditingController service = TextEditingController();

  Map<String, dynamic>? token;

  bool busy = false;

  @override
  void initState() {
    super.initState();

    repo = OperationsRepository(
      ref.read(apiClientProvider),
    );

    service.text = widget.initialServiceLabel ?? '';
  }

  Future<void> join() async {
    final customerName = name.text.trim();
    final customerPhone = phone.text.trim();

    if (customerName.isEmpty) {
      _showMessage('Please enter your name.');
      return;
    }

    if (customerPhone.length < 10) {
      _showMessage('Please enter a valid phone number.');
      return;
    }

    if (busy) return;

    setState(() {
      busy = true;
    });

    try {
      final result = await repo.publicQueue(
        widget.qrCode,
        {
          'customerName': customerName,
          'customerPhone': customerPhone,
          'serviceLabel': service.text.trim(),
        },
      );

      if (!mounted) return;

      setState(() {
        token = result;
      });
    } catch (e) {
      if (!mounted) return;

      _showMessage('Unable to join queue: $e');
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Widget _buildQueueForm() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(
          Icons.people_alt_outlined,
          size: 64,
        ),

        const SizedBox(height: 16),

        Text(
          'Join Customer Queue',
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 24),

        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Your Name',
            prefixIcon: Icon(Icons.person_outline),
            border: OutlineInputBorder(),
          ),
        ),

        const SizedBox(height: 16),

        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Phone Number',
            prefixIcon: Icon(Icons.phone_outlined),
            border: OutlineInputBorder(),
          ),
        ),

        const SizedBox(height: 16),

        TextField(
          controller: service,
          decoration: const InputDecoration(
            labelText: 'Service or Combo (Optional)',
            prefixIcon: Icon(Icons.room_service_outlined),
            border: OutlineInputBorder(),
          ),
        ),

        const SizedBox(height: 24),

        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: busy ? null : join,
            child: busy
                ? const SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            )
                : const Text('Get Queue Token'),
          ),
        ),
      ],
    );
  }

  Widget _buildTokenScreen() {
    final currentToken = token!;

    final tokenNumber =
        currentToken['tokenNumber']?.toString() ?? '-';

    final status =
        currentToken['status']?.toString() ?? 'WAITING';

    final customersAhead =
        currentToken['customersAhead']?.toString() ?? '0';

    final trackingReference =
        currentToken['trackingCode']?.toString() ??
            currentToken['id']?.toString() ??
            '';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 64,
            ),

            const SizedBox(height: 16),

            Text(
              'You Joined the Queue!',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 24),

            const Text(
              'YOUR QUEUE TOKEN',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              tokenNumber,
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 20),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('Status'),
                      trailing: Text(status),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.people_outline),
                      title: const Text('Customers Ahead'),
                      trailing: Text(
                        customersAhead,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Your Tracking Reference',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            SelectableText(
              trackingReference,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            const Text(
              'Save this reference and use the same phone number '
                  'to track your queue.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Join Customer Queue'),
      ),
      body: token == null
          ? _buildQueueForm()
          : _buildTokenScreen(),
    );
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    service.dispose();

    super.dispose();
  }
}

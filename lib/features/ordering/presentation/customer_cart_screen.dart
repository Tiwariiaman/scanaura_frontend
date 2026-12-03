import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/order_repository.dart';
import 'customer_checkout_screen.dart';
import 'providers/order_cart_provider.dart';

class CustomerCartScreen extends ConsumerWidget {
  const CustomerCartScreen({super.key, required this.qrCode, required this.repository});
  final String qrCode;
  final OrderRepository repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(orderCartProvider);
    final cart = ref.read(orderCartProvider.notifier);
    final total = lines.fold<double>(0, (sum, line) => sum + line.total);
    return Scaffold(
      appBar: AppBar(title: const Text('Your cart'), actions: [
        if (lines.isNotEmpty) IconButton(tooltip: 'Clear cart', onPressed: cart.clear,
            icon: const Icon(Icons.delete_outline)),
      ]),
      body: lines.isEmpty
          ? const Center(child: Text('Your cart is empty'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: lines.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final line = lines[index];
                return ListTile(
                  title: Text(line.name),
                  subtitle: Text('${line.variantName == null ? '' : '${line.variantName} · ' }₹${line.unitPrice.toStringAsFixed(2)} each'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(onPressed: () => cart.decrement(line.id), icon: const Icon(Icons.remove_circle_outline)),
                    Text('${line.quantity}'),
                    IconButton(onPressed: () => cart.increment(line.id), icon: const Icon(Icons.add_circle_outline)),
                    IconButton(onPressed: () => cart.remove(line.id), icon: const Icon(Icons.close)),
                  ]),
                );
              },
            ),
      bottomNavigationBar: lines.isEmpty ? null : SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Subtotal'), Text('₹${total.toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.titleLarge),
            ]),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => CustomerCheckoutScreen(qrCode: qrCode,
                    lines: lines, repository: repository))),
              child: const Text('Continue to checkout'),
            )),
          ]),
        ),
      ),
    );
  }
}

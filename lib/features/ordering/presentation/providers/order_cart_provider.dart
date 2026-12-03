import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/order_models.dart';

final orderCartProvider =
    StateNotifierProvider<OrderCartNotifier, List<OrderCartLine>>(
  (ref) => OrderCartNotifier(),
);

class OrderCartNotifier extends StateNotifier<List<OrderCartLine>> {
  OrderCartNotifier() : super(const []);

  void addCatalog({required String id, required String name, required double price, String? variantId, String? variantName}) =>
      _add(id: variantId == null ? id : "$id:$variantId", name: variantName == null ? name : "$name ($variantName)", price: price, catalogId: id, variantId: variantId, variantName: variantName);

  void addService({required String id, required String name, required double price}) =>
      _add(id: 'service:$id', name: name, price: price, serviceId: id);

  void addPackage({required String id, required String name, required double price}) =>
      _add(id: 'package:$id', name: name, price: price, packageId: id);

  void _add({required String id, required String name, required double price,
      String? catalogId, String? serviceId, String? packageId, String? variantId, String? variantName}) {
    if (price <= 0) return;
    final index = state.indexWhere((line) => line.id == id);
    if (index >= 0) {
      final old = state[index];
      final next = [...state];
      next[index] = OrderCartLine(id: old.id, name: old.name,
          unitPrice: old.unitPrice, quantity: old.quantity + 1,
          catalogId: old.catalogId, serviceId: old.serviceId, packageId: old.packageId, note: old.note, variantId: old.variantId, variantName: old.variantName);
      state = next;
      return;
    }
    state = [...state, OrderCartLine(id: id, name: name, unitPrice: price,
        quantity: 1, catalogId: catalogId, serviceId: serviceId, packageId: packageId)];
  }

  void increment(String id) => _changeQuantity(id, 1);
  void decrement(String id) => _changeQuantity(id, -1);
  void remove(String id) => state = state.where((line) => line.id != id).toList();
  void clear() => state = const [];

  void _changeQuantity(String id, int delta) {
    final next = <OrderCartLine>[];
    for (final line in state) {
      if (line.id != id) { next.add(line); continue; }
      final quantity = line.quantity + delta;
      if (quantity > 0) {
        next.add(OrderCartLine(id: line.id, name: line.name,
            unitPrice: line.unitPrice, quantity: quantity,
            catalogId: line.catalogId, serviceId: line.serviceId, packageId: line.packageId, note: line.note, variantId: line.variantId, variantName: line.variantName));
      }
    }
    state = next;
  }

  double get subtotal => state.fold(0, (sum, line) => sum + line.total);
}

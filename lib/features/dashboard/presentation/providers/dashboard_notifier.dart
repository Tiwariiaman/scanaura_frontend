import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../business/data/business_repository.dart';
import '../../../business/data/models/business_dashboard_response.dart';
import '../../../menu/data/menu_repository.dart';
import '../../../qr/data/qr_repository.dart';
import '../../../subscription/data/subscription_repository.dart';
import '../../../ordering/data/order_repository.dart';
import '../../../ordering/data/order_dashboard_summary.dart';
import 'dashboard_state.dart';

final dashboardNotifierProvider =
NotifierProvider<
    DashboardNotifier,
    DashboardState>(
  DashboardNotifier.new,
);

class DashboardNotifier
    extends Notifier<DashboardState> {
  late final MenuRepository _menuRepository;
  late final QrRepository _qrRepository;
  late final SubscriptionRepository
  _subscriptionRepository;
  late final BusinessRepository _businessRepository;
  late final OrderRepository _orderRepository;

  @override
  DashboardState build() {
    _menuRepository =
        ref.read(menuRepositoryProvider);

    _qrRepository =
        ref.read(qrRepositoryProvider);

    _subscriptionRepository =
        ref.read(
          subscriptionRepositoryProvider,
        );

    _businessRepository =
        ref.read(businessRepositoryProvider);

    _orderRepository = ref.read(orderRepositoryProvider);

    return const DashboardState();
  }

  Future<void> loadDashboard() async {
    state = state.copyWith(
      status: DashboardStatus.loading,
      clearError: true,
    );

    try {
      final results = await Future.wait([
        _menuRepository.getCatalogs(),
        _menuRepository.getCategories(),
        _qrRepository.getMyQrCodes(),
        _subscriptionRepository.getMySubscription(),
        _businessRepository.getMyDashboard(),
      ]);

      final catalogs =
      results[0] as List;

      final categories =
      results[1] as List;

      final qrCodes =
      results[2] as List;

      final subscription =
      results[3] as dynamic;

      final businessDashboard =
      results[4] as BusinessDashboardResponse;

      // Order financials are an optional dashboard enhancement. A plan-level
      // 403 or a temporarily unavailable order endpoint must never break the
      // existing business/QR dashboard. Services deliberately keep the legacy
      // dashboard and do not request order analytics.
      final businessType = businessDashboard.businessType.trim().toUpperCase();
      final supportsOrderDashboard = const {'FOOD', 'HOTEL', 'RETAIL', 'ECOMMERCE', 'PERSONAL_BRAND'}.contains(businessType);
      final orderSummary = supportsOrderDashboard
          ? await _loadOptionalOrderSummary()
          : null;

      state = state.copyWith(
        status: DashboardStatus.success,

        menuItemCount:
        catalogs.length,

        categoryCount:
        categories.length,

        qrCount:
        qrCodes.length,

        aiImportUsed:
        subscription.aiImportUsed,

        aiImportLimit:
        subscription.aiImportLimit,

        subscription:
        subscription,

        businessDashboard:
        businessDashboard,

        orderSummary: orderSummary,
        clearOrderSummary: orderSummary == null,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        status:
        DashboardStatus.error,
        errorMessage:
        _messageFromException(e),
      );
    }
  }


  Future<OrderDashboardSummary?> _loadOptionalOrderSummary() async {
    try {
      return await _orderRepository.dashboard();
    } catch (_) {
      // Financial analytics are not allowed to take the whole dashboard down.
      return null;
    }
  }

  Future<void> refreshDashboard() async {
    await loadDashboard();
  }

  void clearError() {
    state = state.copyWith(
      clearError: true,
    );
  }

  String _messageFromException(
      Object error,
      ) {
    if (error is Exception) {
      final message =
      error.toString();

      if (message.startsWith(
        'Exception: ',
      )) {
        return message.substring(11);
      }

      return message;
    }

    return 'Unable to load dashboard.';
  }
}
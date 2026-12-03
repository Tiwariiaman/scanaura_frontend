import '../data/models/business_response.dart';

class BusinessFeaturePolicy {
  static String normalizeType(String? value) => (value ?? 'OTHER').trim().toUpperCase();
  static bool isHotel(BusinessResponse? b) => normalizeType(b?.businessType) == 'HOTEL';
  static bool isServices(BusinessResponse? b) => normalizeType(b?.businessType) == 'SERVICES';
  static bool isFood(BusinessResponse? b) => normalizeType(b?.businessType) == 'FOOD';
  static bool supportsFullOrdering(BusinessResponse? b) => const {
    'FOOD', 'RETAIL', 'ECOMMERCE', 'PERSONAL_BRAND', 'HOTEL',
  }.contains(normalizeType(b?.businessType));

  static bool isPlus(String? plan) => (plan ?? '').trim().toUpperCase() == 'PLUS';
  static bool isHotelPro(String? plan) => (plan ?? '').trim().toUpperCase() == 'HOTEL PRO';

  static bool getFullOrdering(BusinessResponse? b, String? plan) =>
      supportsFullOrdering(b) && (isPlus(plan) || (isHotel(b) && isHotelPro(plan)));
  // Temporarily paused for the current release. Keep the implementation and
  // subscription checks in place so these features can be re-enabled later.
  static bool getAppointments(BusinessResponse? b, String? plan) => false;
  static bool getQueue(BusinessResponse? b, String? plan) => false;
  static bool getHotelOperations(BusinessResponse? b, String? plan) =>
      isHotel(b) && isHotelPro(plan);

  static bool supportsOrders(BusinessResponse? business) {
    final type = normalizeType(business?.businessType);
    return const {
      'FOOD',
      'RETAIL',
      'ECOMMERCE',
      'PERSONAL_BRAND',
    }.contains(type);
  }

  static bool supportsFulfilment(String? type, String fulfilment) {
    switch (normalizeType(type)) {
      case 'FOOD': return const {'DINE_IN', 'TAKEAWAY', 'DELIVERY'}.contains(fulfilment);
      case 'HOTEL': return const {'ROOM_SERVICE', 'SELF_SERVICE'}.contains(fulfilment);
      case 'RETAIL': case 'ECOMMERCE': case 'PERSONAL_BRAND':
        return const {'DELIVERY', 'PICKUP'}.contains(fulfilment);
      default: return false;
    }
  }
}

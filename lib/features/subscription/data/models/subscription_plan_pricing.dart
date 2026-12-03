/// Single source of truth for the plan prices and frontend-visible limits.
///
/// Keep these values aligned with the Basic/Plus seed data and production
/// Flyway pricing migration in the backend repository.
class SubscriptionPlanPricing {
  const SubscriptionPlanPricing({
    required this.name,
    required this.description,
    required this.monthlyPrice,
    required this.halfYearlyPrice,
    required this.yearlyPrice,
    required this.aiImportLimit,
  });

  final String name;
  final String description;
  final String monthlyPrice;
  final String halfYearlyPrice;
  final String yearlyPrice;
  final int aiImportLimit;

  static const basic = SubscriptionPlanPricing(
    name: 'Basic',
    description: 'Digital business page and essential tools.',
    monthlyPrice: '₹99',
    halfYearlyPrice: '₹499',
    yearlyPrice: '₹999',
    aiImportLimit: 3,
  );

  static const plus = SubscriptionPlanPricing(
    name: 'Plus',
    description: 'Everything in Basic, plus advanced ordering capabilities.',
    monthlyPrice: '₹199',
    halfYearlyPrice: '₹999',
    yearlyPrice: '₹1,999',
    aiImportLimit: 5,
  );

  static const hotelPro = SubscriptionPlanPricing(
    name: 'Hotel Pro',
    description: 'Complete hotel booking, room management, guest operations and room-service ordering.',
    monthlyPrice: '—',
    halfYearlyPrice: '—',
    yearlyPrice: '₹3,999',
    aiImportLimit: 5,
  );

  static const List<SubscriptionPlanPricing> all = [basic, plus, hotelPro];

  static SubscriptionPlanPricing? find(String name) {
    final normalizedName = name.trim().toLowerCase();
    for (final plan in all) {
      if (plan.name.toLowerCase() == normalizedName) {
        return plan;
      }
    }
    return null;
  }

  String priceForCycle(String billingCycle) {
    switch (billingCycle.toUpperCase()) {
      case 'MONTHLY':
        return monthlyPrice;
      case 'HALF_YEARLY':
        return halfYearlyPrice;
      case 'YEARLY':
        return yearlyPrice;
      default:
        return monthlyPrice;
    }
  }

  static String billingCycleLabel(String billingCycle) {
    switch (billingCycle.toUpperCase()) {
      case 'MONTHLY':
        return 'Monthly';
      case 'HALF_YEARLY':
        return '6 months';
      case 'YEARLY':
        return 'Yearly';
      default:
        return 'Monthly';
    }
  }
}

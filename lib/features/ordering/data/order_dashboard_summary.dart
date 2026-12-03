class OrderDashboardSummary {
  const OrderDashboardSummary({
    this.totalOrders = 0,
    this.pendingOrders = 0,
    this.completedOrders = 0,
    this.totalOrderAmount = 0,
    this.collectedAmount = 0,
    this.pendingAmount = 0,
  });

  final int totalOrders;
  final int pendingOrders;
  final int completedOrders;
  final double totalOrderAmount;
  final double collectedAmount;
  final double pendingAmount;

  factory OrderDashboardSummary.fromJson(Map<String, dynamic> json) {
    num number(dynamic value) => value is num ? value : num.tryParse(value?.toString() ?? '') ?? 0;
    return OrderDashboardSummary(
      totalOrders: number(json['totalOrders']).toInt(),
      pendingOrders: number((json['countsByStatus'] as Map?)?['PENDING']).toInt(),
      completedOrders: number((json['countsByStatus'] as Map?)?['COMPLETED']).toInt(),
      totalOrderAmount: number(json['totalOrderAmount']).toDouble(),
      collectedAmount: number(json['collectedAmount']).toDouble(),
      pendingAmount: number(json['pendingAmount']).toDouble(),
    );
  }
}

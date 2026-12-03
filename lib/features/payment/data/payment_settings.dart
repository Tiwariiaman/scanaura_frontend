class PaymentOption {
  const PaymentOption({required this.fulfilmentType, required this.paymentMethod, required this.enabled, required this.available, this.unavailableReason});
  final String fulfilmentType;
  final String paymentMethod;
  final bool enabled;
  final bool available;
  final String? unavailableReason;
  factory PaymentOption.fromJson(Map<String, dynamic> json) => PaymentOption(
    fulfilmentType: (json['fulfilmentType'] ?? '').toString().toUpperCase(),
    paymentMethod: (json['paymentMethod'] ?? '').toString().toUpperCase(),
    enabled: json['enabled'] == true,
    available: json['available'] == true,
    unavailableReason: json['unavailableReason']?.toString(),
  );
  Map<String, dynamic> toJson() => {
    'fulfilmentType': fulfilmentType,
    'paymentMethod': paymentMethod,
    'enabled': enabled,
  };
}

class PaymentSettings {
  const PaymentSettings({required this.options, required this.onlineGatewayConfigured});
  final List<PaymentOption> options;
  final bool onlineGatewayConfigured;
  factory PaymentSettings.fromJson(Map<String, dynamic> json) => PaymentSettings(
    options: (json['options'] as List? ?? const [])
      .whereType<Map>()
      .map((e) => PaymentOption.fromJson(Map<String, dynamic>.from(e)))
      .toList(growable: false),
    onlineGatewayConfigured: json['onlineGatewayConfigured'] == true,
  );
}

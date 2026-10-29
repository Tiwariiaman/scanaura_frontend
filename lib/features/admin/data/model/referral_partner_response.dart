class ReferralPartnerResponse {
  const ReferralPartnerResponse({required this.id, required this.name, required this.phone, required this.pin, required this.active, required this.businessCount});
  final String id;
  final String name;
  final String phone;
  final String pin;
  final bool active;
  final int businessCount;
  factory ReferralPartnerResponse.fromJson(Map<String, dynamic> json) => ReferralPartnerResponse(
    id: json['id']?.toString() ?? json['partnerId']?.toString() ?? '',
    name: json['name'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    pin: json['pin'] as String? ?? '',
    active: json['active'] as bool? ?? true,
    businessCount: (json['businessCount'] as num?)?.toInt() ?? 0,
  );
}

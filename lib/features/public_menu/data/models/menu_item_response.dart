class MenuItemResponse {
  const MenuItemResponse({
    this.id,
    required this.name,
    required this.description,
    required this.price,
    this.originalPrice,
    this.offerPrice,
    this.discountPercentage,
    required this.imageUrl,
    required this.veg,
    required this.available,
    required this.bestSeller,
    required this.recommended,
    this.priceAvailable = true,
    this.variants = const [],
  });

  final String? id;
  final String name;
  final String? description;
  /// Effective customer-facing price.
  final double price;
  final double? originalPrice;
  final double? offerPrice;
  final double? discountPercentage;
  final bool priceAvailable;
  final List<Map<String, dynamic>> variants;
  final String? imageUrl;
  final bool veg;
  final bool available;
  final bool bestSeller;
  final bool recommended;

  bool get hasDiscount =>
      originalPrice != null && offerPrice != null && offerPrice! < originalPrice!;

  factory MenuItemResponse.fromJson(Map<String, dynamic> json) {
    final legacyPrice = (json['price'] as num?)?.toDouble();
    final original = (json['originalPrice'] as num?)?.toDouble() ?? legacyPrice;
    final offer = (json['offerPrice'] as num?)?.toDouble();
    final effective = offer ?? original ?? legacyPrice ?? 0;
    double? discount = (json['discountPercentage'] as num?)?.toDouble();
    if (discount == null && original != null && offer != null && original > 0) {
      discount = ((original - offer) / original) * 100;
    }

    return MenuItemResponse(
      id: json['id']?.toString(),
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      price: effective,
      originalPrice: original,
      offerPrice: offer,
      discountPercentage: discount,
      priceAvailable: legacyPrice != null || original != null || offer != null,
      imageUrl: json['imageUrl'] as String?,
      veg: json['veg'] as bool? ?? true,
      available: json['available'] as bool? ?? false,
      bestSeller: json['bestSeller'] as bool? ?? false,
      recommended: json['recommended'] as bool? ?? false,
      variants: (json['variants'] as List? ?? const []).whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'price': priceAvailable ? price : null,
      'originalPrice': originalPrice,
      'offerPrice': offerPrice,
      'discountPercentage': discountPercentage,
      'imageUrl': imageUrl,
      'veg': veg,
      'available': available,
      'bestSeller': bestSeller,
      'recommended': recommended,
      'variants': variants,
    };
  }
}

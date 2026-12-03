class CatalogResponse {
  const CatalogResponse({
    required this.id,
    this.categoryId,
    this.categoryName,
    required this.name,
    this.description,
    required this.price,
    this.originalPrice,
    this.offerPrice,
    this.discountPercentage,
    this.imageUrl,
    required this.veg,
    required this.available,
    required this.bestSeller,
    required this.recommended,
    required this.displayOrder,
    required this.active,
    this.imagePublicId,
    this.priceAvailable = true,
    this.variants = const [],
  });

  final String id;
  final String? categoryId;
  final String? categoryName;
  final String name;
  final String? description;

  /// Effective customer-facing price (offer price when available).
  final double price;
  final double? originalPrice;
  final double? offerPrice;
  final double? discountPercentage;
  final bool priceAvailable;
  final String? imageUrl;

  final bool veg;
  final bool available;
  final bool bestSeller;
  final bool recommended;
  final int displayOrder;
  final bool active;
  final String? imagePublicId;
  final List<Map<String, dynamic>> variants;

  bool get hasDiscount =>
      originalPrice != null &&
      offerPrice != null &&
      offerPrice! < originalPrice!;

  factory CatalogResponse.fromJson(Map<String, dynamic> json) {
    final legacyPrice = (json['price'] as num?)?.toDouble();
    final original = (json['originalPrice'] as num?)?.toDouble() ?? legacyPrice;
    final offer = (json['offerPrice'] as num?)?.toDouble();
    final effective = offer ?? original ?? legacyPrice ?? 0;

    double? discount = (json['discountPercentage'] as num?)?.toDouble();
    if (discount == null && original != null && offer != null && original > 0) {
      discount = ((original - offer) / original) * 100;
    }

    return CatalogResponse(
      id: json['id'] as String,
      categoryId: json['categoryId'] as String?,
      categoryName: json['categoryName'] as String?,
      name: json['name'] as String,
      description: json['description'] as String?,
      price: effective,
      originalPrice: original,
      offerPrice: offer,
      discountPercentage: discount,
      priceAvailable: legacyPrice != null || original != null || offer != null,
      imageUrl: json['imageUrl'] as String?,
      veg: json['veg'] as bool? ?? true,
      available: json['available'] as bool? ?? true,
      bestSeller: json['bestSeller'] as bool? ?? false,
      recommended: json['recommended'] as bool? ?? false,
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      active: json['active'] as bool? ?? true,
      imagePublicId: json['imagePublicId'] as String?,
      variants: (json['variants'] as List? ?? const []).whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList(),
    );
  }
}

class CatalogRequest {
  const CatalogRequest({
    this.categoryId,
    required this.name,
    this.description,
    this.price,
    this.originalPrice,
    this.offerPrice,
    this.imageUrl,
    this.veg = true,
    this.available = true,
    this.active = true,
    this.bestSeller = false,
    this.recommended = false,
    this.displayOrder = 0,
    this.imagePublicId,
    this.variants = const [],
  });

  final String? categoryId;
  final String name;
  final String? description;

  /// Legacy effective price retained for API compatibility.
  final double? price;
  final double? originalPrice;
  final double? offerPrice;

  final String? imageUrl;
  final bool veg;
  final bool available;
  final bool active;
  final bool bestSeller;
  final bool recommended;
  final int displayOrder;
  final String? imagePublicId;
  final List<Map<String, dynamic>> variants;

  Map<String, dynamic> toJson() {
    return {
      if (categoryId != null) 'categoryId': categoryId,
      'name': name,
      if (description != null && description!.trim().isNotEmpty)
        'description': description,
      // `price` remains for older API consumers. New backend versions use the
      // explicit originalPrice/offerPrice pair as the source of truth.
      'price': price,
      'originalPrice': originalPrice,
      'offerPrice': offerPrice,
      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
        'imageUrl': imageUrl,
      'veg': veg,
      'available': available,
      'active': active,
      'bestSeller': bestSeller,
      'recommended': recommended,
      'displayOrder': displayOrder,
      'imagePublicId': imagePublicId,
      'variants': variants,
    };
  }
}

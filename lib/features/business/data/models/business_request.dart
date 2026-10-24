enum BusinessType {
  food,
  hotel,
  retail,
  ecommerce,
  services,
  personalBrand,
  other,
}

extension BusinessTypeExtension on BusinessType {
  String get apiValue {
    switch (this) {
      case BusinessType.food:
        return 'FOOD';

      case BusinessType.hotel:
        return 'HOTEL';

      case BusinessType.retail:
        return 'RETAIL';

      case BusinessType.ecommerce:
        return 'ECOMMERCE';

      case BusinessType.services:
        return 'SERVICES';

      case BusinessType.personalBrand:
        return 'PERSONAL_BRAND';

      case BusinessType.other:
        return 'OTHER';
    }
  }

  String get displayName {
    switch (this) {
      case BusinessType.food:
        return 'Food';

      case BusinessType.hotel:
        return 'Hotel';

      case BusinessType.retail:
        return 'Retail';

      case BusinessType.ecommerce:
        return 'E-commerce';

      case BusinessType.services:
        return 'Services';

      case BusinessType.personalBrand:
        return 'Personal Brand';

      case BusinessType.other:
        return 'Other';
    }
  }
}

class BusinessRequest {
  const BusinessRequest({
    required this.businessName,
    required this.businessType,
    required this.phone,
    this.logoUrl,
    this.whatsapp,
    this.email,
    this.address,
    this.city,
    this.state,
    this.country,
    this.pincode,
    this.website,
    this.description,
    this.upiId,
    this.googleReviewUrl,
    this.googleReviewEnabled,
    this.paymentEnabled,
    this.logoPublicId,
    this.instagramUrl,
    this.instagramEnabled,
    this.facebookUrl,
    this.facebookEnabled,
    this.youtubeUrl,
    this.youtubeEnabled,
    this.brandColor,

    this.googleMapsUrl,
    this.callEnabled,
    this.whatsappEnabled,
    this.mapsEnabled,
    this.galleryEnabled,
    this.publicSlug,
    this.dineInEnabled,
    this.takeawayEnabled,
    this.deliveryEnabled,
    this.roomServiceEnabled,
    this.selfServiceEnabled,
    this.pickupEnabled,
  });

  final String businessName;
  final BusinessType businessType;
  final String phone;

  final String? whatsapp;
  final String? email;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? pincode;

  final String? website;
  final String? description;

  final String? upiId;

  final String? googleReviewUrl;
  final bool? googleReviewEnabled;
  final bool? paymentEnabled;

  final String? instagramUrl;
  final bool? instagramEnabled;

  final String? facebookUrl;
  final bool? facebookEnabled;

  final String? youtubeUrl;
  final bool? youtubeEnabled;

  final String? brandColor;

  final String? logoUrl;
  final String? logoPublicId;

  // Google Maps
  final String? googleMapsUrl;

  // Feature controls
  final bool? callEnabled;
  final bool? whatsappEnabled;
  final bool? mapsEnabled;
  final bool? galleryEnabled;

  final String? publicSlug;
  final bool? dineInEnabled;
  final bool? takeawayEnabled;
  final bool? deliveryEnabled;
  final bool? roomServiceEnabled;
  final bool? selfServiceEnabled;
  final bool? pickupEnabled;

  Map<String, dynamic> toJson() {
    return {
      'businessName': businessName,
      'businessType': businessType.apiValue,
      'phone': phone,

      'whatsapp': whatsapp,
      'email': email,

      'address': address,
      'city': city,
      'state': state,
      'country': country,
      'pincode': pincode,

      'website': website,
      'description': description,

      'upiId': upiId,

      'googleReviewUrl': googleReviewUrl,
      'googleReviewEnabled': googleReviewEnabled,
      'paymentEnabled': paymentEnabled,

      'logoUrl': logoUrl,
      'logoPublicId': logoPublicId,

      'instagramUrl': instagramUrl,
      'instagramEnabled': instagramEnabled,

      'facebookUrl': facebookUrl,
      'facebookEnabled': facebookEnabled,

      'youtubeUrl': youtubeUrl,
      'youtubeEnabled': youtubeEnabled,

      'brandColor': brandColor,

      // Google Maps
      'googleMapsUrl': googleMapsUrl,

      // Feature controls
      'callEnabled': callEnabled,
      'whatsappEnabled': whatsappEnabled,
      'mapsEnabled': mapsEnabled,
      'galleryEnabled': galleryEnabled,

      'publicSlug': publicSlug,
      'dineInEnabled': dineInEnabled,
      'takeawayEnabled': takeawayEnabled,
      'deliveryEnabled': deliveryEnabled,
      'roomServiceEnabled': roomServiceEnabled,
      'selfServiceEnabled': selfServiceEnabled,
      'pickupEnabled': pickupEnabled,
    };
  }
}
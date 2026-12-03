class ServiceOffering {
  const ServiceOffering({required this.id, required this.name, this.description, this.originalPrice, this.offerPrice, this.durationMinutes, this.imageUrl, this.available = true, this.active = true, this.categoryId});
  final String id, name; final String? description, imageUrl, categoryId; final double? originalPrice, offerPrice; final int? durationMinutes; final bool available, active;
  double? get effectivePrice => offerPrice ?? originalPrice;
  factory ServiceOffering.fromJson(Map<String,dynamic> j) => ServiceOffering(id: j['id'].toString(), name: j['name'] as String? ?? '', description: j['description'] as String?, originalPrice: (j['originalPrice'] as num?)?.toDouble(), offerPrice: (j['offerPrice'] as num?)?.toDouble(), durationMinutes: (j['durationMinutes'] as num?)?.toInt(), imageUrl: j['imageUrl'] as String?, available: j['available'] as bool? ?? true, active: j['active'] as bool? ?? true, categoryId: j['categoryId']?.toString());
}

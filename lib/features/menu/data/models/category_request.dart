class CategoryRequest {
  const CategoryRequest({
    required this.name,
    this.displayOrder = 0,
    this.active = true,
  });

  final String name;
  final int displayOrder;
  final bool active;

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'displayOrder': displayOrder,
      'active': active,
    };
  }
}

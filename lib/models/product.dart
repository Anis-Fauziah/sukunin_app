import 'product_variant.dart';

class Product {
  final int id;
  final int sellerId;
  final String name;
  final String? description;
  final String? imageUrl;
  final String category;
  final bool isActive;
  final String? sellerName; // Populated by sql join
  final String? createdAt;
  final List<ProductVariant> variants;
  final int sold;

  Product({
    required this.id,
    required this.sellerId,
    required this.name,
    this.description,
    this.imageUrl,
    required this.category,
    required this.isActive,
    this.sellerName,
    this.createdAt,
    required this.variants,
    this.sold = 0,
  });

  int get minPrice {
    if (variants.isEmpty) return 0;
    return variants.map((v) => v.price).reduce((min, val) => val < min ? val : min);
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    var list = json['variants'] as List?;
    List<ProductVariant> variantsList = list != null
        ? list.map((i) => ProductVariant.fromJson(i as Map<String, dynamic>)).toList()
        : [];

    return Product(
      id: json['id'] is String ? int.parse(json['id']) : json['id'],
      sellerId: json['seller_id'] is String ? int.parse(json['seller_id']) : json['seller_id'],
      name: json['name'] ?? '',
      description: json['description'],
      imageUrl: json['image_url'],
      category: json['category'] ?? 'sukun',
      isActive: json['is_active'] is int
          ? json['is_active'] == 1
          : (json['is_active'] is bool ? json['is_active'] : true),
      sellerName: json['seller_name'],
      createdAt: json['created_at'],
      variants: variantsList,
      sold: json['sold'] is String ? int.parse(json['sold']) : (json['sold'] ?? 0),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'seller_id': sellerId,
      'name': name,
      'description': description,
      'image_url': imageUrl,
      'category': category,
      'is_active': isActive ? 1 : 0,
      'seller_name': sellerName,
      'created_at': createdAt,
      'variants': variants.map((v) => v.toJson()).toList(),
      'sold': sold,
    };
  }
}

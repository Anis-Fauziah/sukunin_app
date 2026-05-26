class ProductVariant {
  final int id;
  final int productId;
  final String sizeName;
  final int? weightGram;
  final int price;
  final int stock;
  final String? sku;
  final bool isAvailable;

  ProductVariant({
    required this.id,
    required this.productId,
    required this.sizeName,
    this.weightGram,
    required this.price,
    required this.stock,
    this.sku,
    required this.isAvailable,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      id: json['id'] is String ? int.parse(json['id']) : json['id'],
      productId: json['product_id'] is String ? int.parse(json['product_id']) : json['product_id'],
      sizeName: json['size_name'] ?? '',
      weightGram: json['weight_gram'] != null
          ? (json['weight_gram'] is String ? int.tryParse(json['weight_gram']) : json['weight_gram'] as int)
          : null,
      price: json['price'] is String ? int.parse(json['price']) : json['price'] as int,
      stock: json['stock'] is String ? int.parse(json['stock']) : json['stock'] as int,
      sku: json['sku'],
      isAvailable: json['is_available'] is int
          ? json['is_available'] == 1
          : (json['is_available'] is bool ? json['is_available'] : true),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'product_id': productId,
      'size_name': sizeName,
      'weight_gram': weightGram,
      'price': price,
      'stock': stock,
      'sku': sku,
      'is_available': isAvailable ? 1 : 0,
    };
  }
}

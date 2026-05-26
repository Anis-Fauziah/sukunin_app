class Order {
  final int id;
  final int buyerId;
  final int sellerId;
  final int productId;
  final int? variantId;
  final String? variantSize;
  final int? price;
  final int quantity;
  final String status; // 'pending', 'diproses', 'dikirim', 'selesai'
  final String? productName;
  final String? buyerName;
  final String? sellerName;
  final String? createdAt;
  final int? addressId;
  final String? notes;
  final String? paymentMethod;
  final int? deliveryFee;
  final int? totalAmount;
  final int? grandTotal;
  final String? transactionId;

  // Joined buyer/seller details
  final String? buyerEmail;
  final String? buyerPhone;
  final String? sellerEmail;
  final String? sellerPhone;

  // Joined address details
  final String? addressReceiverName;
  final String? addressPhoneNumber;
  final String? addressLine;
  final String? addressCity;
  final String? addressDistrict;
  final String? addressPostalCode;
  final String? addressNotes;

  Order({
    required this.id,
    required this.buyerId,
    required this.sellerId,
    required this.productId,
    this.variantId,
    this.variantSize,
    this.price,
    required this.quantity,
    required this.status,
    this.productName,
    this.buyerName,
    this.sellerName,
    this.createdAt,
    this.addressId,
    this.notes,
    this.paymentMethod,
    this.deliveryFee,
    this.totalAmount,
    this.grandTotal,
    this.transactionId,
    this.buyerEmail,
    this.buyerPhone,
    this.sellerEmail,
    this.sellerPhone,
    this.addressReceiverName,
    this.addressPhoneNumber,
    this.addressLine,
    this.addressCity,
    this.addressDistrict,
    this.addressPostalCode,
    this.addressNotes,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] is String ? int.parse(json['id']) : json['id'],
      buyerId: json['buyer_id'] is String ? int.parse(json['buyer_id']) : json['buyer_id'],
      sellerId: json['seller_id'] is String ? int.parse(json['seller_id']) : json['seller_id'],
      productId: json['product_id'] is String ? int.parse(json['product_id']) : json['product_id'],
      variantId: json['variant_id'] != null
          ? (json['variant_id'] is String ? int.parse(json['variant_id']) : json['variant_id'])
          : null,
      variantSize: json['variant_size'],
      price: json['price'] != null
          ? (json['price'] is String ? int.parse(json['price']) : json['price'])
          : null,
      quantity: json['quantity'] is String ? int.parse(json['quantity']) : json['quantity'],
      status: json['status'] ?? 'pending',
      productName: json['product_name'],
      buyerName: json['buyer_name'],
      sellerName: json['seller_name'],
      createdAt: json['created_at'],
      addressId: json['address_id'] != null
          ? (json['address_id'] is String ? int.parse(json['address_id']) : json['address_id'])
          : null,
      notes: json['notes'],
      paymentMethod: json['payment_method'],
      deliveryFee: json['delivery_fee'] != null
          ? (json['delivery_fee'] is String ? int.parse(json['delivery_fee']) : json['delivery_fee'])
          : null,
      totalAmount: json['total_amount'] != null
          ? (json['total_amount'] is String ? int.parse(json['total_amount']) : json['total_amount'])
          : null,
      grandTotal: json['grand_total'] != null
          ? (json['grand_total'] is String ? int.parse(json['grand_total']) : json['grand_total'])
          : null,
      transactionId: json['transaction_id'],
      buyerEmail: json['buyer_email'],
      buyerPhone: json['buyer_phone'],
      sellerEmail: json['seller_email'],
      sellerPhone: json['seller_phone'],
      addressReceiverName: json['address_receiver_name'],
      addressPhoneNumber: json['address_phone_number'],
      addressLine: json['address_line'],
      addressCity: json['address_city'],
      addressDistrict: json['address_district'],
      addressPostalCode: json['address_postal_code'],
      addressNotes: json['address_notes'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'buyer_id': buyerId,
      'seller_id': sellerId,
      'product_id': productId,
      'variant_id': variantId,
      'variant_size': variantSize,
      'price': price,
      'quantity': quantity,
      'status': status,
      'product_name': productName,
      'buyer_name': buyerName,
      'seller_name': sellerName,
      'created_at': createdAt,
      'address_id': addressId,
      'notes': notes,
      'payment_method': paymentMethod,
      'delivery_fee': deliveryFee,
      'total_amount': totalAmount,
      'grand_total': grandTotal,
      'transaction_id': transactionId,
      'buyer_email': buyerEmail,
      'buyer_phone': buyerPhone,
      'seller_email': sellerEmail,
      'seller_phone': sellerPhone,
      'address_receiver_name': addressReceiverName,
      'address_phone_number': addressPhoneNumber,
      'address_line': addressLine,
      'address_city': addressCity,
      'address_district': addressDistrict,
      'address_postal_code': addressPostalCode,
      'address_notes': addressNotes,
    };
  }
}

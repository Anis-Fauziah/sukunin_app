class Address {
  final int id;
  final int userId;
  final String label;
  final String receiverName;
  final String phoneNumber;
  final String addressLine;
  final String city;
  final String district;
  final String postalCode;
  final bool isDefault;
  final String? notes;

  Address({
    required this.id,
    required this.userId,
    required this.label,
    required this.receiverName,
    required this.phoneNumber,
    required this.addressLine,
    required this.city,
    required this.district,
    required this.postalCode,
    required this.isDefault,
    this.notes,
  });

  factory Address.fromJson(Map<String, dynamic> json) {
    return Address(
      id: json['id'],
      userId: json['user_id'],
      label: json['label'],
      receiverName: json['receiver_name'],
      phoneNumber: json['phone_number'],
      addressLine: json['address_line'],
      city: json['city'],
      district: json['district'],
      postalCode: json['postal_code'],
      isDefault: json['is_default'] == 1 || json['is_default'] == true,
      notes: json['notes'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'label': label,
      'receiver_name': receiverName,
      'phone_number': phoneNumber,
      'address_line': addressLine,
      'city': city,
      'district': district,
      'postal_code': postalCode,
      'is_default': isDefault ? 1 : 0,
      'notes': notes,
    };
  }
}

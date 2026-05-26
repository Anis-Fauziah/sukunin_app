class User {
  final int id;
  final String name;
  final String email;
  final String role; // 'buyer' or 'seller'
  final String? phone;
  final String? fullName;
  final String? avatarUrl;
  final String? fcmToken;
  final String? createdAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.fullName,
    this.avatarUrl,
    this.fcmToken,
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] is String ? int.parse(json['id']) : json['id'],
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? 'buyer',
      phone: json['phone'],
      fullName: json['full_name'],
      avatarUrl: json['avatar_url'],
      fcmToken: json['fcm_token'],
      createdAt: json['created_at'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'phone': phone,
      'full_name': fullName,
      'avatar_url': avatarUrl,
      'fcm_token': fcmToken,
      'created_at': createdAt,
    };
  }
}

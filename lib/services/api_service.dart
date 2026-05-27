import 'dart:convert';
import 'package:http/http.dart' as http_package;
import '../utils/constants.dart';
import '../models/product.dart';
import '../models/order.dart';
import '../utils/internet_checker.dart';

// ignore: camel_case_types
class http {
  static Future<http_package.Response> get(Uri url, {Map<String, String>? headers}) async {
    final hasInternet = await InternetChecker.hasInternet();
    if (!hasInternet) {
      throw Exception('Tidak ada koneksi internet');
    }
    return http_package.get(url, headers: headers);
  }

  static Future<http_package.Response> post(Uri url, {Map<String, String>? headers, Object? body, Encoding? encoding}) async {
    final hasInternet = await InternetChecker.hasInternet();
    if (!hasInternet) {
      throw Exception('Tidak ada koneksi internet');
    }
    return http_package.post(url, headers: headers, body: body, encoding: encoding);
  }

  static Future<http_package.Response> put(Uri url, {Map<String, String>? headers, Object? body, Encoding? encoding}) async {
    final hasInternet = await InternetChecker.hasInternet();
    if (!hasInternet) {
      throw Exception('Tidak ada koneksi internet');
    }
    return http_package.put(url, headers: headers, body: body, encoding: encoding);
  }

  static Future<http_package.Response> delete(Uri url, {Map<String, String>? headers, Object? body, Encoding? encoding}) async {
    final hasInternet = await InternetChecker.hasInternet();
    if (!hasInternet) {
      throw Exception('Tidak ada koneksi internet');
    }
    return http_package.delete(url, headers: headers, body: body, encoding: encoding);
  }
}


class ApiService {
  // Login Endpoint
  static Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data; // Expects JSON containing 'token' and 'user' map
    } else {
      throw Exception(data['message'] ?? 'Failed to login');
    }
  }

  // Login with Google Endpoint
  static Future<Map<String, dynamic>> loginWithGoogle(
      String email, String name, String role) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/login-google'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'name': name,
        'role': role,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data; // Expects JSON containing 'token' and 'user' map
    } else {
      throw Exception(data['message'] ?? 'Failed to login with Google');
    }
  }

  // Register Endpoint
  static Future<Map<String, dynamic>> register(
      String name, String email, String password, String role, String phone) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'full_name': name,
        'email': email,
        'password': password,
        'role': role,
        'phone': phone,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 201) {
      return data;
    } else {
      throw Exception(data['message'] ?? 'Failed to register');
    }
  }

  // Get All Products
  static Future<List<Product>> getProducts() async {
    final response = await http.get(Uri.parse('${Constants.baseUrl}/products'));
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => Product.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load products');
    }
  }

  // Create Product (Seller Only)
  static Future<int> createProduct(
    String token,
    String name,
    String description,
    String? imageUrl,
    String category,
    bool isActive,
  ) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/products'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'name': name,
        'description': description,
        'image_url': imageUrl,
        'category': category,
        'is_active': isActive,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 201) {
      return data['productId'] is String ? int.parse(data['productId']) : data['productId'];
    } else {
      throw Exception(data['message'] ?? 'Failed to create product');
    }
  }

  // Update Product (Seller Only)
  static Future<void> updateProduct(
    String token,
    int productId,
    String name,
    String description,
    String? imageUrl,
    String category,
    bool isActive,
  ) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/products/$productId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'name': name,
        'description': description,
        'image_url': imageUrl,
        'category': category,
        'is_active': isActive,
      }),
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to update product');
    }
  }

  // Delete Product (Seller Only)
  static Future<void> deleteProduct(String token, int productId) async {
    final response = await http.delete(
      Uri.parse('${Constants.baseUrl}/products/$productId'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to delete product');
    }
  }

  // Create Product Variant (Seller Only)
  static Future<void> createVariant(
    String token,
    int productId,
    String sizeName,
    int? weightGram,
    int price,
    int stock,
    String? sku,
    bool isAvailable,
  ) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/products/$productId/variants'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'size_name': sizeName,
        'weight_gram': weightGram,
        'price': price,
        'stock': stock,
        'sku': sku,
        'is_available': isAvailable,
      }),
    );
    if (response.statusCode != 201) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to create product variant');
    }
  }

  // Update Product Variant (Seller Only)
  static Future<void> updateVariant(
    String token,
    int variantId,
    String sizeName,
    int? weightGram,
    int price,
    int stock,
    String? sku,
    bool isAvailable,
  ) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/products/variants/$variantId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'size_name': sizeName,
        'weight_gram': weightGram,
        'price': price,
        'stock': stock,
        'sku': sku,
        'is_available': isAvailable,
      }),
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to update product variant');
    }
  }

  // Delete Product Variant (Seller Only)
  static Future<void> deleteVariant(String token, int variantId) async {
    final response = await http.delete(
      Uri.parse('${Constants.baseUrl}/products/variants/$variantId'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to delete product variant');
    }
  }

  // Create Order (Buyer Only)
  static Future<void> createOrder(
    String token,
    int productId,
    int variantId,
    int quantity,
    int? addressId,
    String? notes,
    String paymentMethod,
    int deliveryFee,
    int totalAmount,
    int grandTotal, {
    String? transactionId,
  }) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/orders'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'product_id': productId,
        'variant_id': variantId,
        'quantity': quantity,
        'address_id': addressId,
        'notes': notes,
        'payment_method': paymentMethod,
        'delivery_fee': deliveryFee,
        'total_amount': totalAmount,
        'grand_total': grandTotal,
        'transaction_id': transactionId,
      }),
    );
    if (response.statusCode != 201) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to create order');
    }
  }

  // Get Orders (Buyer/Seller Specific)
  static Future<List<Order>> getOrders(String token, String role, int userId) async {
    final endpoint = role == 'seller' ? 'orders/seller/$userId' : 'orders/buyer/$userId';
    final response = await http.get(
      Uri.parse('${Constants.baseUrl}/$endpoint'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => Order.fromJson(json)).toList();
    } else {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to fetch orders');
    }
  }

  // Update Order Status (Seller Only)
  static Future<void> updateOrderStatus(String token, int orderId, String status) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/orders/$orderId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'status': status}),
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to update order status');
    }
  }

  // Save / Update user FCM Token on Backend
  static Future<void> updateFcmToken(String token, String fcmToken) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/users/fcm'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'fcm_token': fcmToken}),
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to update FCM token');
    }
  }

  // --- PASSWORD RESET & SHIPPING ADDRESS API HELPMETHODS ---

  static Future<void> resetPassword(String email, String newPassword) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/auth/reset-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'newPassword': newPassword}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw Exception(data['message'] ?? 'Gagal me-reset password');
    }
  }

  static Future<List<dynamic>> getAddresses(String token, int userId) async {
    final response = await http.get(
      Uri.parse('${Constants.baseUrl}/addresses/$userId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to load addresses');
    }
  }

  static Future<void> addAddress(String token, Map<String, dynamic> data) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/addresses'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(data),
    );
    if (response.statusCode != 201) {
      final errData = jsonDecode(response.body);
      throw Exception(errData['message'] ?? 'Failed to add address');
    }
  }

  static Future<void> updateAddress(String token, int addressId, Map<String, dynamic> data) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/addresses/$addressId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(data),
    );
    if (response.statusCode != 200) {
      final errData = jsonDecode(response.body);
      throw Exception(errData['message'] ?? 'Failed to update address');
    }
  }

  static Future<void> deleteAddress(String token, int addressId) async {
    final response = await http.delete(
      Uri.parse('${Constants.baseUrl}/addresses/$addressId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      final errData = jsonDecode(response.body);
      throw Exception(errData['message'] ?? 'Failed to delete address');
    }
  }

  static Future<void> setDefaultAddress(String token, int addressId) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/addresses/$addressId/default'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      final errData = jsonDecode(response.body);
      throw Exception(errData['message'] ?? 'Failed to set default address');
    }
  }

  static Future<int> getShippingCost(String token, String city, int totalAmount) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/shipping/cost'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'city': city, 'totalAmount': totalAmount}),
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['cost'] ?? 20000;
    } else {
      throw Exception('Failed to calculate shipping cost');
    }
  }

  // Get Notifications (Buyer)
  static Future<List<Map<String, dynamic>>> getNotifications(String token, int buyerId) async {
    final response = await http.get(
      Uri.parse('${Constants.baseUrl}/notifications/buyer/$buyerId'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.cast<Map<String, dynamic>>();
    } else {
      final errData = jsonDecode(response.body);
      throw Exception(errData['message'] ?? 'Failed to fetch notifications');
    }
  }

  // Mark all notifications as read (Buyer)
  static Future<void> markNotificationsAsRead(String token) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/notifications/read'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode != 200) {
      final errData = jsonDecode(response.body);
      throw Exception(errData['message'] ?? 'Failed to mark notifications as read');
    }
  }

  // Send Notification (Seller)
  static Future<void> sendNotification(
    String token,
    int? buyerId,
    String title,
    String body,
    String type,
  ) async {
    final response = await http.post(
      Uri.parse('${Constants.baseUrl}/notifications/send'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'buyer_id': buyerId,
        'title': title,
        'body': body,
        'type': type,
      }),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      final errData = jsonDecode(response.body);
      throw Exception(errData['message'] ?? 'Failed to send notification');
    }
  }

  // Update Profile
  static Future<Map<String, dynamic>> updateProfile(
    String token,
    String fullName,
    String phone,
    String? avatarUrl,
  ) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/users/profile'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'full_name': fullName,
        'phone': phone,
        'avatar_url': avatarUrl,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data;
    } else {
      throw Exception(data['message'] ?? 'Failed to update profile');
    }
  }

  // Change Password
  static Future<void> changePassword(
    String token,
    String oldPassword,
    String newPassword,
  ) async {
    final response = await http.put(
      Uri.parse('${Constants.baseUrl}/users/change-password'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'old_password': oldPassword,
        'new_password': newPassword,
      }),
    );
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['message'] ?? 'Failed to change password');
    }
  }
}

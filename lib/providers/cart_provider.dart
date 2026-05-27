import 'package:flutter/material.dart';
import '../models/product.dart';
import '../models/product_variant.dart';
import '../models/cart_item.dart';
import '../services/api_service.dart';

class CartProvider extends ChangeNotifier {
  final Map<int, CartItem> _items = {};
  bool _isLoading = false;

  Map<int, CartItem> get items => _items;
  bool get isLoading => _isLoading;

  int get itemCount => _items.length;

  // Calculates total price of all items in cart based on variant prices
  int get totalAmount {
    var total = 0;
    _items.forEach((key, cartItem) {
      total += cartItem.variant.price * cartItem.quantity;
    });
    return total;
  }

  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  // Adds a product variant to the cart or increments its count
  void addItem(Product product, ProductVariant variant, {int quantity = 1}) {
    if (_items.containsKey(variant.id)) {
      _items.update(
        variant.id,
        (existingCartItem) => CartItem(
          product: existingCartItem.product,
          variant: existingCartItem.variant,
          quantity: existingCartItem.quantity + quantity,
        ),
      );
    } else {
      _items.putIfAbsent(
        variant.id,
        () => CartItem(product: product, variant: variant, quantity: quantity),
      );
    }
    notifyListeners();
  }

  // Updates item quantity directly
  void updateQuantity(int variantId, int quantity) {
    if (_items.containsKey(variantId)) {
      if (quantity <= 0) {
        removeItem(variantId);
      } else {
        _items[variantId]!.quantity = quantity;
        notifyListeners();
      }
    }
  }

  // Removes a variant from the cart
  void removeItem(int variantId) {
    _items.remove(variantId);
    notifyListeners();
  }

  // Clears the cart
  void clear() {
    _items.clear();
    notifyListeners();
  }

  // Processes checkout for all items in the cart using variants and checkout details
  Future<void> checkout({
    required String token,
    required int? addressId,
    required String? notes,
    required String paymentMethod,
    required int deliveryFee,
    required int totalAmount,
    required int grandTotal,
  }) async {
    if (_items.isEmpty) return;
    
    _setLoading(true);
    try {
      // Generate a unique transaction ID for this checkout session
      final String transactionId = 'TXN${DateTime.now().millisecondsSinceEpoch}${_items.length}';

      // Loop through cart items and send orders to API with variant details
      for (var cartItem in _items.values) {
        await ApiService.createOrder(
          token,
          cartItem.product.id,
          cartItem.variant.id,
          cartItem.quantity,
          addressId,
          notes,
          paymentMethod,
          deliveryFee,
          totalAmount,
          grandTotal,
          transactionId: transactionId,
        );
      }
      clear(); // Clear the cart upon successful checkout
    } catch (e) {
      debugPrint('CartProvider: Checkout failed: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }
}

import 'package:flutter/material.dart';
import '../models/product.dart';
import '../services/api_service.dart';

class ProductProvider extends ChangeNotifier {
  List<Product> _products = [];
  bool _isLoading = false;

  List<Product> get products => _products;
  bool get isLoading => _isLoading;

  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  // Fetch all products from server
  Future<void> fetchProducts() async {
    _setLoading(true);
    try {
      _products = await ApiService.getProducts();
    } catch (e) {
      debugPrint('ProductProvider: Error fetching products: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Create Product (Seller only)
  Future<int> createProduct(
    String token,
    String name,
    String description,
    String? imageUrl,
    String category,
    bool isActive,
  ) async {
    _setLoading(true);
    try {
      final newId = await ApiService.createProduct(
        token,
        name,
        description,
        imageUrl,
        category,
        isActive,
      );
      await fetchProducts(); // Refresh list automatically
      return newId;
    } catch (e) {
      debugPrint('ProductProvider: Error creating product: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Update Product details (Seller only)
  Future<void> updateProduct(
    String token,
    int productId,
    String name,
    String description,
    String? imageUrl,
    String category,
    bool isActive,
  ) async {
    _setLoading(true);
    try {
      await ApiService.updateProduct(
        token,
        productId,
        name,
        description,
        imageUrl,
        category,
        isActive,
      );
      await fetchProducts(); // Refresh list automatically
    } catch (e) {
      debugPrint('ProductProvider: Error updating product: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Delete Product (Seller only)
  Future<void> deleteProduct(String token, int productId) async {
    _setLoading(true);
    try {
      await ApiService.deleteProduct(token, productId);
      await fetchProducts(); // Refresh list automatically
    } catch (e) {
      debugPrint('ProductProvider: Error deleting product: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Create Product Variant (Seller only)
  Future<void> createVariant(
    String token,
    int productId,
    String sizeName,
    int? weightGram,
    int price,
    int stock,
    String? sku,
    bool isAvailable,
  ) async {
    _setLoading(true);
    try {
      await ApiService.createVariant(
        token,
        productId,
        sizeName,
        weightGram,
        price,
        stock,
        sku,
        isAvailable,
      );
      await fetchProducts(); // Refresh list automatically
    } catch (e) {
      debugPrint('ProductProvider: Error creating variant: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Update Product Variant (Seller only)
  Future<void> updateVariant(
    String token,
    int variantId,
    String sizeName,
    int? weightGram,
    int price,
    int stock,
    String? sku,
    bool isAvailable,
  ) async {
    _setLoading(true);
    try {
      await ApiService.updateVariant(
        token,
        variantId,
        sizeName,
        weightGram,
        price,
        stock,
        sku,
        isAvailable,
      );
      await fetchProducts(); // Refresh list automatically
    } catch (e) {
      debugPrint('ProductProvider: Error updating variant: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Delete Product Variant (Seller only)
  Future<void> deleteVariant(String token, int variantId) async {
    _setLoading(true);
    try {
      await ApiService.deleteVariant(token, variantId);
      await fetchProducts(); // Refresh list automatically
    } catch (e) {
      debugPrint('ProductProvider: Error deleting variant: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }
}

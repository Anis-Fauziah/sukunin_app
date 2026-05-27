import 'package:flutter/material.dart';
import '../models/address.dart';
import '../services/api_service.dart';

class AddressProvider extends ChangeNotifier {
  List<Address> _addresses = [];
  Address? _selectedAddress;
  bool _isLoading = false;

  List<Address> get addresses => _addresses;
  Address? get selectedAddress => _selectedAddress;
  bool get isLoading => _isLoading;

  void selectAddress(Address address) {
    _selectedAddress = address;
    notifyListeners();
  }

  Future<void> fetchAddresses(String token, int userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final List<dynamic> raw = await ApiService.getAddresses(token, userId);
      _addresses = raw.map((json) => Address.fromJson(json)).toList();
      
      // Auto-set selected address to default if available
      if (_addresses.isNotEmpty) {
        final defAddress = _addresses.firstWhere(
          (addr) => addr.isDefault,
          orElse: () => _addresses.first,
        );
        _selectedAddress = defAddress;
      } else {
        _selectedAddress = null;
      }
    } catch (e) {
      debugPrint('AddressProvider: Fetch error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addAddress(String token, Map<String, dynamic> data, int userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      await ApiService.addAddress(token, data);
      await fetchAddresses(token, userId);
    } catch (e) {
      debugPrint('AddressProvider: Add error: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateAddress(String token, int addressId, Map<String, dynamic> data, int userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      await ApiService.updateAddress(token, addressId, data);
      await fetchAddresses(token, userId);
    } catch (e) {
      debugPrint('AddressProvider: Update error: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteAddress(String token, int addressId, int userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      await ApiService.deleteAddress(token, addressId);
      await fetchAddresses(token, userId);
    } catch (e) {
      debugPrint('AddressProvider: Delete error: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setDefaultAddress(String token, int addressId, int userId) async {
    _isLoading = true;
    notifyListeners();
    try {
      await ApiService.setDefaultAddress(token, addressId);
      await fetchAddresses(token, userId);
    } catch (e) {
      debugPrint('AddressProvider: Set default error: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Cost calculation on backend, falling back to local calculation if needed
  Future<int> calculateShippingCost(String token, int totalBelanja) async {
    if (totalBelanja >= 100000) {
      return 0; // Free shipping threshold met
    }
    if (_selectedAddress == null) {
      return 10000; // default minimum
    }
    try {
      return await ApiService.getShippingCost(token, _selectedAddress!.city, totalBelanja);
    } catch (e) {
      debugPrint('AddressProvider: Calculate shipping cost error: $e');
      // Local fallback calculation formula
      final cityLower = _selectedAddress!.city.toLowerCase();
      if (cityLower.contains('sleman') || cityLower.contains('jogja') || cityLower.contains('yogyakarta') || cityLower.contains('bantul') || cityLower.contains('kulon progo') || cityLower.contains('gunung kidul')) {
        return 10000;
      } else if (cityLower.contains('jakarta') || cityLower.contains('bandung') || cityLower.contains('semarang') || cityLower.contains('surabaya') || cityLower.contains('solo') || cityLower.contains('malang')) {
        return 20000;
      } else {
        return 30000;
      }
    }
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/fcm_service.dart';

class AuthProvider extends ChangeNotifier {
  User? _user;
  String? _token;
  bool _isLoading = false;

  User? get user => _user;
  String? get token => _token;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _token != null;
  String get role => _user?.role ?? 'buyer';

  AuthProvider() {
    checkAuthStatus();
  }

  // Helper method to toggle loading state
  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  // Checks stored authentication state on app startup
  Future<void> checkAuthStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final userJson = prefs.getString('user');

      if (token != null && userJson != null) {
        _token = token;
        _user = User.fromJson(jsonDecode(userJson));
        notifyListeners();
        
        // Sync the device's FCM token to the server
        FcmService.saveTokenToServer(token);
      }
    } catch (e) {
      debugPrint('Auth: Error checking auth status: $e');
    }
  }

  // Register a new user
  Future<void> register(String name, String email, String password, String role, String phone) async {
    _setLoading(true);
    try {
      await ApiService.register(name, email, password, role, phone);
    } catch (e) {
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Login existing user
  Future<void> login(String email, String password) async {
    _setLoading(true);
    try {
      final data = await ApiService.login(email, password);
      _token = data['token'];
      _user = User.fromJson(data['user']);

      // Persist auth details locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', _token!);
      await prefs.setString('user', jsonEncode(_user!.toJson()));

      notifyListeners();
      
      // Update the FCM Token on the server for real-time notifications
      await FcmService.saveTokenToServer(_token!);
    } catch (e) {
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Login via Google Sign-In
  Future<void> loginWithGoogle(String email, String name, String role) async {
    _setLoading(true);
    try {
      final data = await ApiService.loginWithGoogle(email, name, role);
      _token = data['token'];
      _user = User.fromJson(data['user']);

      // Persist auth details locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', _token!);
      await prefs.setString('user', jsonEncode(_user!.toJson()));

      notifyListeners();
      
      // Update the FCM Token on the server for real-time notifications
      await FcmService.saveTokenToServer(_token!);
    } catch (e) {
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Logout user and clear local data
  Future<void> logout() async {
    _setLoading(true);
    try {
      // Attempt to clear FCM token on server so the user doesn't receive notifications after logging out
      if (_token != null) {
        try {
          await ApiService.updateFcmToken(_token!, '');
        } catch (e) {
          debugPrint('Auth: Failed to clear FCM token from server on logout: $e');
        }
      }

      _token = null;
      _user = null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('token');
      await prefs.remove('user');

      notifyListeners();
    } catch (e) {
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Update Profile
  Future<void> updateProfile(String fullName, String phone, String? avatarUrl) async {
    if (_token == null) return;
    _setLoading(true);
    try {
      final res = await ApiService.updateProfile(_token!, fullName, phone, avatarUrl);
      _user = User.fromJson(res['user']);
      
      // Update Shared Preferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user', jsonEncode(_user!.toJson()));
      notifyListeners();
    } catch (e) {
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  // Change Password
  Future<void> changePassword(String oldPassword, String newPassword) async {
    if (_token == null) return;
    _setLoading(true);
    try {
      await ApiService.changePassword(_token!, oldPassword, newPassword);
    } catch (e) {
      rethrow;
    } finally {
      _setLoading(false);
    }
  }
}

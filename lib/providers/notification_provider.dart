import 'package:flutter/material.dart';
import '../services/api_service.dart';

class NotificationProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;

  List<Map<String, dynamic>> get notifications => _notifications;
  bool get isLoading => _isLoading;

  int get unreadCount {
    return _notifications.where((n) {
      final isRead = n['is_read'];
      // MySQL BOOLEAN returns 0 or 1, or sometimes bool.
      return isRead == 0 || isRead == false || isRead == null;
    }).length;
  }

  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  Future<void> fetchNotifications(String token, int userId) async {
    _setLoading(true);
    try {
      _notifications = await ApiService.getNotifications(token, userId);
      notifyListeners();
    } catch (e) {
      debugPrint('NotificationProvider: Error fetching notifications: $e');
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> markAllAsRead(String token) async {
    try {
      await ApiService.markNotificationsAsRead(token);
      // Update local state immediately
      for (var n in _notifications) {
        n['is_read'] = 1;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('NotificationProvider: Error marking notifications as read: $e');
      rethrow;
    }
  }
}

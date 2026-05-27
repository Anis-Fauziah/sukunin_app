import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'api_service.dart';
import '../firebase_options.dart';

// Top-level or static background message handler is required by Firebase
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint("FCM: Handling a background message: ${message.messageId}");
  
  // Show manual local notification if it's a data-only message in background
  if (message.notification == null && message.data.isNotEmpty) {
    final title = message.data['title'] ?? 'Notifikasi Baru';
    final body = message.data['body'] ?? 'Anda menerima update baru.';
    final orderIdStr = message.data['orderId'];
    final int notificationId = orderIdStr != null ? (int.tryParse(orderIdStr) ?? message.hashCode) : message.hashCode;

    final FlutterLocalNotificationsPlugin localNotificationsPlugin = FlutterLocalNotificationsPlugin();
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );
    await localNotificationsPlugin.initialize(initializationSettings);

    const AndroidNotificationDetails androidPlatformChannelSpecifics = AndroidNotificationDetails(
      'sukunin_high_importance_channel',
      'Sukunin Notifications',
      channelDescription: 'Real-time order notifications for Sukunin app',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await localNotificationsPlugin.show(
      notificationId,
      title,
      body,
      platformChannelSpecifics,
      payload: message.data.toString(),
    );
  }
}

class FcmService {
  static final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // Initialize Firebase and notification listeners
  static Future<void> init() async {
    try {
      // 1. Initialize Firebase
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

      // 2. Setup Background Message Handler
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // 3. Setup Local Notifications configuration
      await _initLocalNotifications();

      // 4. Set Foreground Notification Options
      await _firebaseMessaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 5. Handle Foreground Messages (app is open and active)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint("FCM: Received message in foreground!");
        debugPrint("FCM: Message data: ${message.data}");

        final title = message.notification?.title ?? message.data['title'] ?? 'Notifikasi Baru';
        final body = message.notification?.body ?? message.data['body'] ?? 'Ada pesanan/update baru';
        final orderIdStr = message.data['orderId'];
        final int notificationId = orderIdStr != null ? (int.tryParse(orderIdStr) ?? message.hashCode) : message.hashCode;

        showLocalNotification(
          notificationId,
          title,
          body,
          message.data.toString(),
        );
      });
    } catch (e) {
      debugPrint("FCM: Error initializing Firebase / FCM: $e");
    }
  }

  // Request Notification Permissions from User
  static Future<void> requestPermissions() async {
    try {
      NotificationSettings settings = await _firebaseMessaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      debugPrint('FCM: User granted permission: ${settings.authorizationStatus}');

      // Request local notifications permission for Android 13+
      final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
          _localNotificationsPlugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        await androidImplementation.requestNotificationsPermission();
        debugPrint('FCM: Requested Android local notifications permission.');
      }
    } catch (e) {
      debugPrint('FCM: Error requesting permissions: $e');
    }
  }

  // Get FCM Token for the Device
  static Future<String?> getToken() async {
    try {
      String? token = await _firebaseMessaging.getToken();
      debugPrint('FCM: Token retrieved: $token');
      return token;
    } catch (e) {
      debugPrint('FCM: Failed to get FCM Token: $e');
      return null;
    }
  }

  // Send the FCM Token to our Backend
  static Future<void> saveTokenToServer(String authToken) async {
    final token = await getToken();
    if (token != null) {
      try {
        await ApiService.updateFcmToken(authToken, token);
        debugPrint('FCM: Token successfully saved to server.');
      } catch (e) {
        debugPrint('FCM: Failed to save FCM Token to server: $e');
      }
    }
  }

  // Initialize Local Notifications Plugin
  static Future<void> _initLocalNotifications() async {
    // Standard icon configuration (uses application icon)
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await _localNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        debugPrint("FCM: Local notification clicked: ${details.payload}");
      },
    );

    // Programmatically create high-importance notification channel for Android
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _localNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'sukunin_high_importance_channel',
      'Sukunin Notifications',
      description: 'Real-time order notifications for Sukunin app',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );

    if (androidImplementation != null) {
      await androidImplementation.createNotificationChannel(channel);
      debugPrint("FCM: Programmatically created/updated high-importance Android channel.");
    }
  }

  // Display Foreground Local Notification
  static Future<void> showLocalNotification(
      int id, String title, String body, String payload) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'sukunin_high_importance_channel',
      'Sukunin Notifications',
      channelDescription: 'Real-time order notifications for Sukunin app',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
      playSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await _localNotificationsPlugin.show(
      id,
      title,
      body,
      platformChannelSpecifics,
      payload: payload,
    );
  }
}

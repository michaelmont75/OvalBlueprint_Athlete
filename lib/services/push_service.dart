import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('Background push: Firebase not initialized. $error');
  }

  debugPrint(
    'Background push received: ${message.messageId} '
    '${message.notification?.title} ${message.notification?.body}',
  );
}

class PushService {
  PushService({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  Future<void> initialize({
    void Function(Map<String, dynamic> data)? onNotificationTap,
  }) async {
    try {
      await Firebase.initializeApp();
    } catch (error) {
      debugPrint('Push disabled: Firebase configuration is missing. $error');
      return;
    }

    try {
      final messaging = FirebaseMessaging.instance;

      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await messaging.register();
      final fcmToken = await messaging.onRegistered.first.timeout(
        const Duration(seconds: 10),
        onTimeout: () => '',
      );
      if (fcmToken.isNotEmpty) {
        await _register(fcmToken);
      }

      messaging.onRegistered.listen(_register);

      FirebaseMessaging.onMessage.listen((message) {
        debugPrint(
          'Push received: ${message.notification?.title} ${message.notification?.body}',
        );
      });

      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        onNotificationTap?.call(message.data);
      });

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        onNotificationTap?.call(initial.data);
      }
    } catch (error) {
      debugPrint('Push initialization failed: $error');
    }
  }

  Future<void> _register(String token) async {
    final platform =
        defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
    await _apiService.registerDevice(token, platform);
  }
}

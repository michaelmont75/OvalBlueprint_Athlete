import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_service.dart';
import 'push_inbox.dart';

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

  await _storeWorkoutPush(message);
}

Future<void> _storeWorkoutPush(RemoteMessage message) async {
  final inbox = PushInbox.instance;
  await inbox.load();
  await inbox.add(_entryFor(message));
}

PushWorkoutEntry _entryFor(RemoteMessage message) {
  final data = message.data;
  final workoutId = int.tryParse(data['workoutId'] ?? '');
  final planId = int.tryParse(data['planId'] ?? '');

  return PushWorkoutEntry(
    id:
        message.messageId ??
        '${message.sentTime ?? DateTime.now().microsecondsSinceEpoch}',
    title: message.notification?.title ?? 'New workout',
    body: message.notification?.body ?? '',
    receivedAt: message.sentTime ?? DateTime.now(),
    planId: planId,
    workoutIds: workoutId == null || workoutId == 0 ? const [] : [workoutId],
    seen: false,
  );
}

class PushService {
  PushService({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  Future<void> initialize({
    void Function(Map<String, dynamic> data)? onNotificationTap,
  }) async {
    final inbox = PushInbox.instance;
    await inbox.load();

    try {
      await Firebase.initializeApp();
    } catch (error) {
      debugPrint('Push disabled: Firebase configuration is missing. $error');
      return;
    }

    try {
      final messaging = FirebaseMessaging.instance;

      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('Notification permission: ${settings.authorizationStatus}');

      try {
        await messaging.register();
        messaging.onRegistered.listen(_register);
      } catch (error) {
        debugPrint('FCM register() failed (continuing with getToken): $error');
      }

      var fcmToken = '';
      try {
        fcmToken = await messaging.getToken() ?? '';
        if (fcmToken.isNotEmpty) {
          debugPrint('FCM token received (${fcmToken.length} chars).');
        }
      } catch (error) {
        debugPrint('FCM getToken failed: $error');
      }

      if (fcmToken.isEmpty) {
        fcmToken = await messaging.onRegistered.first.timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            debugPrint('Timed out waiting for FCM registration.');
            return '';
          },
        );
        if (fcmToken.isNotEmpty) {
          debugPrint(
            'FCM token received via onRegistered (${fcmToken.length} chars).',
          );
        }
      }

      if (fcmToken.isEmpty) {
        debugPrint(
          'No FCM token (permission: ${settings.authorizationStatus}). Device not registered for push.',
        );
      } else {
        await _register(fcmToken);
        debugPrint('Device registration request sent.');
      }

      FirebaseMessaging.onMessage.listen((message) async {
        debugPrint(
          'Push received: ${message.notification?.title} ${message.notification?.body}',
        );
        await inbox.add(_entryFor(message));
      });

      FirebaseMessaging.onMessageOpenedApp.listen((message) async {
        await inbox.add(_entryFor(message).copyWith(seen: true));
        onNotificationTap?.call(message.data);
      });

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        await inbox.add(_entryFor(initial).copyWith(seen: true));
        onNotificationTap?.call(initial.data);
      }
    } catch (error) {
      debugPrint('Push initialization failed: $error');
    }
  }

  Future<void> _register(String token) async {
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    await _apiService.registerDevice(token, platform);
  }
}

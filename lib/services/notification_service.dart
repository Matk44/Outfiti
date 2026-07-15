import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Handles push notifications: permission prompt (first launch), FCM token
/// collection (to `fcmTokens/{uid}`), and foreground display.
///
/// Sending is done server-side by the weekly `sendWeeklyMostTried` Cloud
/// Function; this only secures permission + tokens and renders foreground
/// alerts. Uses the custom harp chime so an Outfiti alert sounds distinct from
/// a normal notification.
///
/// The sound file must exist in BOTH native locations (NOT Flutter assets):
///   Android: android/app/src/main/res/raw/harp_strum.wav  (ref: 'harp_strum')
///   iOS:     ios/Runner/harp_strum.wav, added to the Runner target in Xcode
///            (Copy Bundle Resources)                        (ref: 'harp_strum.wav')
///
/// Defensive by design: every step is wrapped so notification setup can never
/// block or crash app startup.
class NotificationService {
  static const String _channelId = 'drops';
  static const String _channelName = 'Weekly Outfit Trends';
  static const String _channelDesc =
      'Weekly most-tried outfits and new drops';
  static const String _soundName = 'harp_strum'; // Android raw res name
  static const String _iosSound = 'harp_strum.wav'; // file in iOS bundle

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    try {
      // 1) Permission (shows the OS prompt on first launch; iOS + Android 13+).
      await _messaging.requestPermission();

      // Show foreground alerts with sound on iOS.
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 2) Local-notifications plugin + the Android channel (default sound).
      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            // firebase_messaging already requested iOS permission.
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );

      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(_soundName),
        ),
      );

      // 3) Token: store now (if signed in) and on every refresh / sign-in.
      final token = await _messaging.getToken();
      await _storeToken(token);
      _messaging.onTokenRefresh.listen(_storeToken);
      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (user != null) await _storeToken(await _messaging.getToken());
      });

      // 4) Foreground messages → show with the default chime.
      FirebaseMessaging.onMessage.listen(_showForeground);
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  Future<void> _storeToken(String? token) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || token == null || token.isEmpty) return;
      await FirebaseFirestore.instance.collection('fcmTokens').doc(uid).set({
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Failed to store FCM token: $e');
    }
  }

  void _showForeground(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    try {
      _local.show(
        notification.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.high,
            priority: Priority.high,
            sound: RawResourceAndroidNotificationSound(_soundName),
          ),
          iOS: DarwinNotificationDetails(
            presentSound: true,
            sound: _iosSound,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Failed to show foreground notification: $e');
    }
  }
}

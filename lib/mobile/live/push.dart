import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Messages that reach the phone when the app is closed. Firebase shows those
/// by itself; while the app is open this shows them the same way.
class PhoneMessages {
  final _tray = FlutterLocalNotificationsPlugin();
  bool _on = false;

  /// The name the server gives its messages.
  static const _channel = AndroidNotificationChannel(
      'high_importance_channel', 'Work messages',
      description: 'Tasks, approvals, visits and payments', importance: Importance.max);

  /// Gives [onAddress] the phone's address for messages, now and whenever it
  /// changes, and [onTap] what a tapped message is about. A phone without
  /// Google services stays quiet.
  Future<void> start(
      {required ValueChanged<String> onAddress,
      required ValueChanged<Map<String, dynamic>> onTap,
      required VoidCallback onArrived}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      if (!_on) {
        await Firebase.initializeApp();
        await _tray.initialize(
            const InitializationSettings(
                android: AndroidInitializationSettings('@drawable/ic_notification')),
            onDidReceiveNotificationResponse: (r) => onTap(jsonDecode(r.payload ?? '{}')));
        await _tray
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(_channel);
        final fire = FirebaseMessaging.instance;
        fire.onTokenRefresh.listen(onAddress);
        FirebaseMessaging.onMessageOpenedApp.listen((m) => onTap(m.data));
        FirebaseMessaging.onMessage.listen((m) {
          _show(m);
          onArrived();
        });
        _on = true;
        if (await fire.getInitialMessage() case final first?) onTap(first.data);
      }
      final address = await FirebaseMessaging.instance.getToken();
      if (address != null) onAddress(address);
    } on Exception catch (e) {
      debugPrint('No phone messages: $e');
    }
  }

  void _show(RemoteMessage m) {
    final title = m.notification?.title, text = m.notification?.body;
    if (title == null && text == null) return;
    _tray.show(
        m.hashCode, title, text,
        NotificationDetails(
            android: AndroidNotificationDetails(_channel.id, _channel.name,
                icon: '@drawable/ic_notification',
                importance: Importance.max,
                priority: Priority.high)),
        payload: jsonEncode(m.data));
  }
}

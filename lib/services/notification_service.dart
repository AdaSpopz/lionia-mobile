import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'lionia_reminders';
  static const String _channelName = 'Lionia Reminders';
  static const String _channelDesc = 'Task and focus reminders for Lionia';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  Timer? _inAppTimer;

  Future<void> init() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    try {
      await _plugin.initialize(initSettings);
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      _initialized = true;
    } catch (_) {
      // Safe fallback in headless/unit test environments.
    }
  }

  Future<bool> requestPermission() async {
    await init();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      final already = await android.areNotificationsEnabled();
      if (already == true) return true;
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> showNow({
    required int id,
    required String title,
    required String body,
    bool playSound = true,
  }) async {
    await init();
    final granted = await requestPermission();
    if (!granted) return false;
    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      playSound: playSound,
      enableVibration: true,
    );
    final details = NotificationDetails(android: androidDetails);
    try {
      await _plugin.show(id, title, body, details);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> playFocusAlertSound({
    required String title,
    required String body,
  }) async {
    await showNow(
      id: 3001,
      title: title,
      body: body,
      playSound: true,
    );
  }

  Future<void> schedulePeriodic({
    required bool enabled,
    required String title,
    required String body,
    int intervalMinutes = 60,
  }) async {
    await init();
    _inAppTimer?.cancel();
    _inAppTimer = null;
    try {
      await _plugin.cancel(1001);
      if (!enabled) return;

      final mins = intervalMinutes.clamp(1, 1440);
      _inAppTimer = Timer.periodic(Duration(minutes: mins), (_) {
        showNow(id: 1002, title: title, body: body);
      });

      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      );
      const details = NotificationDetails(android: androidDetails);
      final interval = mins >= 1440 ? RepeatInterval.daily : RepeatInterval.hourly;
      await _plugin.periodicallyShow(
        1001,
        title,
        body,
        interval,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {}
  }
}

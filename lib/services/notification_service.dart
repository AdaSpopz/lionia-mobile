import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    try {
      await _plugin.initialize(initSettings);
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
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      'lionia_reminders',
      'Lionia Reminders',
      channelDescription: 'Task and focus reminders for Lionia',
      importance: Importance.high,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);
    try {
      await _plugin.show(id, title, body, details);
    } catch (_) {}
  }

  Future<void> schedulePeriodic({
    required bool enabled,
    required String title,
    required String body,
    int intervalMinutes = 60,
  }) async {
    await init();
    try {
      await _plugin.cancel(1001);
      if (!enabled) return;
      const androidDetails = AndroidNotificationDetails(
        'lionia_reminders',
        'Lionia Reminders',
        channelDescription: 'Periodic task reminders for Lionia',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
      const details = NotificationDetails(android: androidDetails);
      final interval = intervalMinutes >= 1440
          ? RepeatInterval.daily
          : RepeatInterval.hourly;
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

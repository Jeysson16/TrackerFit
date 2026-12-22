import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

final notificationServiceProvider = Provider((ref) => NotificationService());

class NotificationService {
  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  Future<void> init() async {
    if (_initialized || !_isSupportedPlatform) return;
    try {
      tz.initializeTimeZones();

      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const initializationSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _notificationsPlugin.initialize(initializationSettings);
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  Future<bool> requestPermissions() async {
    if (!_isSupportedPlatform) return false;
    await init();
    if (!_initialized) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await android?.requestNotificationsPermission();
        return granted ?? true;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final granted = await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final mac = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        final granted = await mac?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('NotificationService requestPermissions error: $e');
    }
    return false;
  }

  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    String channelId = 'daily_reminders_channel',
    String channelName = 'Recordatorios diarios',
    String channelDescription =
        'Recordatorios diarios de entrenamiento y alimentación',
  }) async {
    if (!_isSupportedPlatform) return;
    await init();
    if (!_initialized) return;
    try {
      await _notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        _nextInstanceOfTime(TimeOfDay(hour, minute)),
        NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('NotificationService scheduleDailyReminder error: $e');
    }
  }

  Future<void> scheduleDailyRoutineNotification({
    required int id,
    required String title,
    required String body,
    required TimeOfDay time,
  }) {
    return scheduleDailyReminder(
      id: id,
      title: title,
      body: body,
      hour: time.hour,
      minute: time.minute,
      channelId: 'daily_routine_channel',
      channelName: 'Rutina diaria',
      channelDescription: 'Recordatorios para entrenamientos diarios',
    );
  }

  Future<void> cancelNotification(int id) async {
    if (!_isSupportedPlatform || !_initialized) return;
    try {
      await _notificationsPlugin.cancel(id);
    } catch (e) {
      debugPrint('NotificationService cancelNotification error: $e');
    }
  }

  Future<void> cancelAll() async {
    if (!_isSupportedPlatform || !_initialized) return;
    try {
      await _notificationsPlugin.cancelAll();
    } catch (e) {
      debugPrint('NotificationService cancelAll error: $e');
    }
  }

  tz.TZDateTime _nextInstanceOfTime(TimeOfDay time) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  Future<void> showInstantNotification(
    String title,
    String body, {
    int id = 0,
  }) async {
    if (!_isSupportedPlatform) return;
    await init();
    if (!_initialized) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        'instant_channel',
        'Avisos TrackerFit',
        channelDescription: 'Avisos inmediatos de entrenamiento y nutrición',
        importance: Importance.max,
        priority: Priority.high,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      );
      await _notificationsPlugin.show(id, title, body, details);
    } catch (e) {
      debugPrint('NotificationService showInstantNotification error: $e');
    }
  }
}

class TimeOfDay {
  final int hour;
  final int minute;
  const TimeOfDay(this.hour, this.minute);
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/local_storage_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/json_compat.dart';
import '../models/app_notification.dart';

class NotificationsState {
  const NotificationsState({
    required this.items,
    required this.reminders,
    this.workoutAlertsEnabled = true,
  });

  final List<AppNotification> items;
  final List<ReminderConfig> reminders;
  final bool workoutAlertsEnabled;

  int get unreadCount => items.where((item) => !item.isRead).length;

  NotificationsState copyWith({
    List<AppNotification>? items,
    List<ReminderConfig>? reminders,
    bool? workoutAlertsEnabled,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      reminders: reminders ?? this.reminders,
      workoutAlertsEnabled: workoutAlertsEnabled ?? this.workoutAlertsEnabled,
    );
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, NotificationsState>((ref) {
      return NotificationsNotifier(ref.read(notificationServiceProvider));
    });

final unreadNotificationsCountProvider = Provider<int>((ref) {
  return ref.watch(notificationsProvider).unreadCount;
});

class NotificationsNotifier extends StateNotifier<NotificationsState> {
  NotificationsNotifier(this._service)
    : super(_loadInitialState());

  static const _itemsKey = 'items';
  static const _remindersKey = 'reminders';
  static const _workoutAlertsKey = 'workout_alerts_enabled';
  static const _seededKey = 'seeded_v1';

  final NotificationService _service;

  static Box? _openBoxOrNull() {
    if (!Hive.isBoxOpen(LocalStorageService.notificationsBoxName)) {
      return null;
    }
    return Hive.box(LocalStorageService.notificationsBoxName);
  }

  static NotificationsState _loadInitialState() {
    final box = _openBoxOrNull();
    if (box == null) {
      return NotificationsState(
        items: _initialSeedNotifications(),
        reminders: ReminderConfig.defaults(),
      );
    }

    final rawReminders = box.get(_remindersKey);
    final reminders = rawReminders is List && rawReminders.isNotEmpty
        ? rawReminders
              .whereType<Map>()
              .map(
                (entry) =>
                    ReminderConfig.fromJson(Map<String, dynamic>.from(entry)),
              )
              .toList()
        : ReminderConfig.defaults();

    final rawItems = box.get(_itemsKey);
    List<AppNotification> items;
    if (rawItems is List) {
      items = rawItems
          .whereType<Map>()
          .map(
            (entry) =>
                AppNotification.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList();
    } else if (box.get(_seededKey) != true) {
      items = _initialSeedNotifications();
      box.put(_seededKey, true);
      box.put(
        _itemsKey,
        items.map((n) => toJsonCompatibleMap(n.toJson())).toList(),
      );
    } else {
      items = const [];
    }

    final workoutAlerts = box.get(_workoutAlertsKey) != false;
    return NotificationsState(
      items: items,
      reminders: reminders,
      workoutAlertsEnabled: workoutAlerts,
    );
  }

  static List<AppNotification> _initialSeedNotifications() {
    final now = DateTime.now();
    return [
      AppNotification(
        id: 'welcome-reminders',
        title: 'Notificaciones activas',
        body:
            'Configura tus horarios de entrenamiento y comidas en la pestaña Recordatorios para mantener tu racha.',
        category: 'general',
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
      AppNotification(
        id: 'tip-ai-coach',
        title: 'Chat rápido con IA disponible',
        body:
            'Ahora puedes consultar a Gemini desde el encabezado, en medio de tu rutina o desde alimentación.',
        category: 'ai',
        createdAt: now.subtract(const Duration(minutes: 2)),
      ),
    ];
  }

  Future<void> _persist() async {
    final box = _openBoxOrNull();
    if (box == null) return;
    await box.put(
      _itemsKey,
      state.items.map((item) => toJsonCompatibleMap(item.toJson())).toList(),
    );
    await box.put(
      _remindersKey,
      state.reminders.map((r) => toJsonCompatibleMap(r.toJson())).toList(),
    );
    await box.put(_workoutAlertsKey, state.workoutAlertsEnabled);
    await box.put(_seededKey, true);
  }

  Future<void> syncScheduledReminders() async {
    for (final reminder in state.reminders) {
      if (reminder.enabled) {
        await _service.scheduleDailyReminder(
          id: reminder.id,
          title: reminder.title,
          body: reminder.body,
          hour: reminder.hour,
          minute: reminder.minute,
          channelId: reminder.category == 'training'
              ? 'daily_routine_channel'
              : 'daily_nutrition_channel',
          channelName: reminder.category == 'training'
              ? 'Recordatorios de entrenamiento'
              : 'Recordatorios de alimentación',
        );
      } else {
        await _service.cancelNotification(reminder.id);
      }
    }
  }

  Future<void> addNotification({
    required String title,
    required String body,
    required String category,
    bool triggerLocal = false,
  }) async {
    final notification = AppNotification(
      id: const Uuid().v4(),
      title: title,
      body: body,
      category: category,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      items: [notification, ...state.items].take(50).toList(),
    );
    await _persist();
    if (triggerLocal) {
      await _service.showInstantNotification(
        title,
        body,
        id: notification.createdAt.millisecondsSinceEpoch.remainder(100000),
      );
    }
  }

  Future<void> markAsRead(String id) async {
    state = state.copyWith(
      items: state.items
          .map((item) => item.id == id ? item.copyWith(isRead: true) : item)
          .toList(),
    );
    await _persist();
  }

  Future<void> markAllAsRead() async {
    state = state.copyWith(
      items: state.items.map((item) => item.copyWith(isRead: true)).toList(),
    );
    await _persist();
  }

  Future<void> removeNotification(String id) async {
    state = state.copyWith(
      items: state.items.where((item) => item.id != id).toList(),
    );
    await _persist();
  }

  Future<void> clearAll() async {
    state = state.copyWith(items: const []);
    await _persist();
  }

  Future<void> toggleReminder(String key, bool enabled) async {
    if (enabled) {
      await _service.requestPermissions();
    }
    final updated = state.reminders
        .map((r) => r.key == key ? r.copyWith(enabled: enabled) : r)
        .toList();
    state = state.copyWith(reminders: updated);
    await _persist();

    final target = updated.where((r) => r.key == key).firstOrNull;
    if (target == null) return;
    if (target.enabled) {
      await _service.scheduleDailyReminder(
        id: target.id,
        title: target.title,
        body: target.body,
        hour: target.hour,
        minute: target.minute,
        channelId: target.category == 'training'
            ? 'daily_routine_channel'
            : 'daily_nutrition_channel',
        channelName: target.category == 'training'
            ? 'Recordatorios de entrenamiento'
            : 'Recordatorios de alimentación',
      );
    } else {
      await _service.cancelNotification(target.id);
    }
  }

  Future<void> updateReminderTime(String key, int hour, int minute) async {
    final updated = state.reminders
        .map((r) => r.key == key ? r.copyWith(hour: hour, minute: minute) : r)
        .toList();
    state = state.copyWith(reminders: updated);
    await _persist();

    final target = updated.where((r) => r.key == key).firstOrNull;
    if (target != null && target.enabled) {
      await _service.scheduleDailyReminder(
        id: target.id,
        title: target.title,
        body: target.body,
        hour: target.hour,
        minute: target.minute,
        channelId: target.category == 'training'
            ? 'daily_routine_channel'
            : 'daily_nutrition_channel',
        channelName: target.category == 'training'
            ? 'Recordatorios de entrenamiento'
            : 'Recordatorios de alimentación',
      );
    }
  }

  Future<void> toggleWorkoutAlerts(bool enabled) async {
    if (enabled) {
      await _service.requestPermissions();
    }
    state = state.copyWith(workoutAlertsEnabled: enabled);
    await _persist();
  }

  Future<void> sendTestNotification() async {
    await _service.requestPermissions();
    await addNotification(
      title: 'Recordatorio de prueba · TrackerFit',
      body:
          'Las notificaciones están funcionando correctamente para tus entrenamientos y comidas.',
      category: 'general',
      triggerLocal: true,
    );
  }
}

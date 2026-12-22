class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;

  final String category;
  final DateTime createdAt;
  final bool isRead;

  AppNotification copyWith({
    String? id,
    String? title,
    String? body,
    String? category,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return AppNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'category': category,
    'created_at': createdAt.toIso8601String(),
    'is_read': isRead,
  };

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      category: json['category']?.toString() ?? 'general',
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      isRead: json['is_read'] == true,
    );
  }
}

class ReminderConfig {
  const ReminderConfig({
    required this.id,
    required this.key,
    required this.title,
    required this.body,
    required this.category,
    required this.enabled,
    required this.hour,
    required this.minute,
  });

  final int id;
  final String key;
  final String title;
  final String body;
  final String category;
  final bool enabled;
  final int hour;
  final int minute;

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  ReminderConfig copyWith({
    bool? enabled,
    int? hour,
    int? minute,
  }) {
    return ReminderConfig(
      id: id,
      key: key,
      title: title,
      body: body,
      category: category,
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'key': key,
    'title': title,
    'body': body,
    'category': category,
    'enabled': enabled,
    'hour': hour,
    'minute': minute,
  };

  factory ReminderConfig.fromJson(Map<String, dynamic> json) {
    return ReminderConfig(
      id: (json['id'] as num?)?.toInt() ?? 100,
      key: json['key']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      category: json['category']?.toString() ?? 'general',
      enabled: json['enabled'] == true,
      hour: (json['hour'] as num?)?.toInt() ?? 8,
      minute: (json['minute'] as num?)?.toInt() ?? 0,
    );
  }

  static List<ReminderConfig> defaults() => const [
    ReminderConfig(
      id: 101,
      key: 'daily_workout',
      title: 'Hora de entrenar',
      body: 'Tu sesión de hoy te espera en Tracker. ¡A mantener la racha!',
      category: 'training',
      enabled: true,
      hour: 18,
      minute: 0,
    ),
    ReminderConfig(
      id: 201,
      key: 'breakfast',
      title: 'Registra tu desayuno',
      body: 'Empieza el día con energía y registra tu primera comida en NutriApp.',
      category: 'nutrition',
      enabled: true,
      hour: 8,
      minute: 30,
    ),
    ReminderConfig(
      id: 202,
      key: 'lunch',
      title: 'Recordatorio de almuerzo',
      body: '¿Cómo vas con tu proteína hoy? Registra tu almuerzo o toma una foto.',
      category: 'nutrition',
      enabled: true,
      hour: 13,
      minute: 0,
    ),
    ReminderConfig(
      id: 203,
      key: 'dinner',
      title: 'Cierra tus macros en la cena',
      body: 'Revisa cuánto te falta de calorías y proteína antes de cenar.',
      category: 'nutrition',
      enabled: false,
      hour: 20,
      minute: 0,
    ),
    ReminderConfig(
      id: 204,
      key: 'hydration',
      title: 'Pausa de hidratación',
      body: 'Recuerda tomar agua para rendir mejor en tu entrenamiento.',
      category: 'nutrition',
      enabled: false,
      hour: 16,
      minute: 0,
    ),
  ];
}

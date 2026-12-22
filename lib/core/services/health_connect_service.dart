import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:health/health.dart' as hc;

final healthConnectServiceProvider = Provider((ref) => HealthConnectService());

final healthSyncStatusProvider = FutureProvider<HealthSyncStatus>((ref) async {
  return ref.read(healthConnectServiceProvider).getStatus();
});

final healthDailySnapshotProvider = FutureProvider<HealthDailySnapshot?>((
  ref,
) async {
  final service = ref.read(healthConnectServiceProvider);
  final status = await service.getStatus();
  if (!status.isAvailable || !status.isConnected) return null;
  return service.fetchDailySnapshot();
});

final healthSelectedDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final healthSnapshotForDateProvider =
    FutureProvider.family<HealthDailySnapshot?, DateTime>((ref, date) async {
      final service = ref.read(healthConnectServiceProvider);
      final status = await ref.watch(healthSyncStatusProvider.future);
      if (!status.isAvailable || !status.isConnected) return null;
      return service.fetchDailySnapshot(date: date);
    });

final healthHistoryProvider =
    FutureProvider.family<List<HealthDaySummary>, int>((ref, days) async {
      final service = ref.read(healthConnectServiceProvider);
      final status = await ref.watch(healthSyncStatusProvider.future);
      if (!status.isAvailable || !status.isConnected) return const [];
      return service.fetchHistory(days: days);
    });

class HealthSyncStatus {
  const HealthSyncStatus({
    required this.isAvailable,
    required this.isConnected,
    required this.statusLabel,
    this.historyAuthorized = false,
  });

  final bool isAvailable;
  final bool isConnected;
  final String statusLabel;
  final bool historyAuthorized;
}

class HealthDaySummary {
  const HealthDaySummary({
    required this.date,
    required this.steps,
    required this.activeCaloriesKcal,
    required this.distanceMeters,
    required this.sleepHours,
    required this.waterLiters,
  });

  final DateTime date;
  final int steps;
  final double activeCaloriesKcal;
  final double distanceMeters;
  final double sleepHours;
  final double waterLiters;

  double get distanceKm => distanceMeters / 1000.0;
}

class HealthExternalWorkout {
  const HealthExternalWorkout({
    required this.title,
    required this.start,
    required this.end,
    required this.sourceName,
    this.caloriesBurned,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final String sourceName;
  final double? caloriesBurned;

  int get durationMinutes => end.difference(start).inMinutes.clamp(1, 1440);
}

class HealthDailySnapshot {
  const HealthDailySnapshot({
    required this.steps,
    required this.activeCaloriesKcal,
    required this.distanceMeters,
    required this.sleepHours,
    required this.waterLiters,
    required this.recentWorkouts,
    required this.detectedSources,
    required this.syncedAt,
    this.avgHeartRateBpm,
    this.lastHeartRateBpm,
    this.latestWeightKg,
  });

  final int steps;
  final double activeCaloriesKcal;
  final double distanceMeters;
  final double? avgHeartRateBpm;
  final double? lastHeartRateBpm;
  final double sleepHours;
  final double? latestWeightKg;
  final double waterLiters;
  final List<HealthExternalWorkout> recentWorkouts;
  final List<String> detectedSources;
  final DateTime syncedAt;

  double get distanceKm => distanceMeters / 1000.0;
}

/// Conecta TrackerFit bidireccionalmente con Salud de Android (Health Connect),
/// el puente oficial vigente para Google Fit y wearables como FitCloudPro.
class HealthConnectService {
  HealthConnectService({hc.Health? health}) : _health = health ?? hc.Health();

  static const _linksChannel = MethodChannel('trackerfit/links');
  static const googleFitPackage = 'com.google.android.apps.fitness';
  static const fitCloudProPackage = 'com.topstep.fitcloudpro';

  final hc.Health _health;

  static const List<hc.HealthDataType> _readWriteTypes = [
    hc.HealthDataType.STEPS,
    hc.HealthDataType.ACTIVE_ENERGY_BURNED,
    hc.HealthDataType.DISTANCE_DELTA,
    hc.HealthDataType.HEART_RATE,
    hc.HealthDataType.SLEEP_SESSION,
    hc.HealthDataType.WEIGHT,
    hc.HealthDataType.WORKOUT,
    hc.HealthDataType.NUTRITION,
    hc.HealthDataType.WATER,
  ];

  static const List<hc.HealthDataAccess> _readWritePermissions = [
    hc.HealthDataAccess.READ,
    hc.HealthDataAccess.READ,
    hc.HealthDataAccess.READ,
    hc.HealthDataAccess.READ,
    hc.HealthDataAccess.READ,
    hc.HealthDataAccess.READ_WRITE,
    hc.HealthDataAccess.READ_WRITE,
    hc.HealthDataAccess.READ_WRITE,
    hc.HealthDataAccess.READ_WRITE,
  ];

  static const List<hc.HealthDataType> _workoutWriteTypes = [
    hc.HealthDataType.WORKOUT,
  ];
  static const List<hc.HealthDataAccess> _workoutWritePerms = [
    hc.HealthDataAccess.WRITE,
  ];

  static const List<hc.HealthDataType> _nutritionWriteTypes = [
    hc.HealthDataType.NUTRITION,
  ];
  static const List<hc.HealthDataAccess> _nutritionWritePerms = [
    hc.HealthDataAccess.WRITE,
  ];

  static const List<hc.HealthDataType> _waterWriteTypes = [
    hc.HealthDataType.WATER,
  ];
  static const List<hc.HealthDataAccess> _waterWritePerms = [
    hc.HealthDataAccess.WRITE,
  ];

  Future<HealthSyncStatus> getStatus() async {
    if (kIsWeb) {
      return const HealthSyncStatus(
        isAvailable: false,
        isConnected: false,
        statusLabel: 'Disponible solo en Android / iOS',
      );
    }
    try {
      await _health.configure();
      final available = await _health.isHealthConnectAvailable();
      if (!available) {
        return const HealthSyncStatus(
          isAvailable: false,
          isConnected: false,
          statusLabel: 'Health Connect no instalado o desactivado',
        );
      }

      final fullGranted = await _health.hasPermissions(
        _readWriteTypes,
        permissions: _readWritePermissions,
      );
      var historyGranted = false;
      try {
        historyGranted = await _health.isHealthDataHistoryAuthorized();
      } catch (_) {}

      if (fullGranted == true) {
        return HealthSyncStatus(
          isAvailable: true,
          isConnected: true,
          statusLabel: historyGranted
              ? 'Conectado (lectura, escritura e historial)'
              : 'Conectado (lectura y escritura)',
          historyAuthorized: historyGranted,
        );
      }

      final workoutGranted = await _health.hasPermissions(
        _workoutWriteTypes,
        permissions: _workoutWritePerms,
      );
      final stepsGranted = await _health.hasPermissions(
        const [hc.HealthDataType.STEPS],
        permissions: const [hc.HealthDataAccess.READ],
      );
      if (workoutGranted == true || stepsGranted == true) {
        return HealthSyncStatus(
          isAvailable: true,
          isConnected: true,
          statusLabel: 'Conectado con permisos parciales',
          historyAuthorized: historyGranted,
        );
      }

      return const HealthSyncStatus(
        isAvailable: true,
        isConnected: false,
        statusLabel: 'Listo para vincular',
      );
    } catch (_) {
      return const HealthSyncStatus(
        isAvailable: false,
        isConnected: false,
        statusLabel: 'No disponible en este dispositivo',
      );
    }
  }

  Future<bool> connect() async {
    if (kIsWeb) return false;
    try {
      await _health.configure();
      final available = await _health.isHealthConnectAvailable();
      if (!available) {
        await _health.installHealthConnect();
        return false;
      }
      final authorized = await _health.requestAuthorization(
        _readWriteTypes,
        permissions: _readWritePermissions,
      );
      await requestHistoryAccess();
      if (authorized) return true;

      final status = await getStatus();
      return status.isConnected;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestHistoryAccess() async {
    if (kIsWeb) return false;
    try {
      await _health.configure();
      final available = await _health.isHealthDataHistoryAvailable();
      if (!available) return false;
      final already = await _health.isHealthDataHistoryAuthorized();
      if (already) return true;
      return await _health.requestHealthDataHistoryAuthorization();
    } catch (_) {
      return false;
    }
  }

  Future<List<HealthDaySummary>> fetchHistory({
    int days = 7,
    DateTime? endDate,
  }) async {
    final safeDays = days.clamp(1, 30);
    final now = DateTime.now();
    final anchor = endDate ?? now;
    final endDay = DateTime(anchor.year, anchor.month, anchor.day);
    final startDay = endDay.subtract(Duration(days: safeDays - 1));
    final dayKeys = List<DateTime>.generate(
      safeDays,
      (i) => startDay.add(Duration(days: i)),
    );

    if (kIsWeb) {
      return [
        for (final d in dayKeys)
          HealthDaySummary(
            date: d,
            steps: 0,
            activeCaloriesKcal: 0,
            distanceMeters: 0,
            sleepHours: 0,
            waterLiters: 0,
          ),
      ];
    }

    try {
      await _health.configure();
    } catch (_) {
      return const [];
    }

    final queryEnd = endDay
        .add(const Duration(days: 1))
        .subtract(const Duration(milliseconds: 1));
    final clampedEnd = queryEnd.isAfter(now) ? now : queryEnd;

    final stepsByDay = <DateTime, int>{for (final d in dayKeys) d: 0};
    final kcalByDay = <DateTime, double>{for (final d in dayKeys) d: 0};
    final distByDay = <DateTime, double>{for (final d in dayKeys) d: 0};
    final sleepByDay = <DateTime, double>{for (final d in dayKeys) d: 0};
    final waterByDay = <DateTime, double>{for (final d in dayKeys) d: 0};

    DateTime dayKeyOf(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

    for (final d in dayKeys) {
      final dEnd = d
          .add(const Duration(days: 1))
          .subtract(const Duration(milliseconds: 1));
      final effectiveEnd = dEnd.isAfter(now) ? now : dEnd;
      if (effectiveEnd.isBefore(d)) continue;
      try {
        stepsByDay[d] =
            await _health.getTotalStepsInInterval(d, effectiveEnd) ?? 0;
      } catch (_) {}
    }

    Future<List<hc.HealthDataPoint>> safeQuery(
      hc.HealthDataType type,
      DateTime from,
      DateTime to,
    ) async {
      try {
        return await _health.getHealthDataFromTypes(
          types: [type],
          startTime: from,
          endTime: to,
        );
      } catch (_) {
        return const [];
      }
    }

    final kcalPoints = await safeQuery(
      hc.HealthDataType.ACTIVE_ENERGY_BURNED,
      startDay,
      clampedEnd,
    );
    for (final p in kcalPoints) {
      final key = dayKeyOf(p.dateFrom);
      final val = _numericValue(p);
      if (val != null && val > 0 && kcalByDay.containsKey(key)) {
        kcalByDay[key] = (kcalByDay[key] ?? 0) + val;
      }
    }

    final distPoints = await safeQuery(
      hc.HealthDataType.DISTANCE_DELTA,
      startDay,
      clampedEnd,
    );
    for (final p in distPoints) {
      final key = dayKeyOf(p.dateFrom);
      final val = _numericValue(p);
      if (val != null && val > 0 && distByDay.containsKey(key)) {
        distByDay[key] = (distByDay[key] ?? 0) + val;
      }
    }

    final sleepPoints = await safeQuery(
      hc.HealthDataType.SLEEP_SESSION,
      startDay.subtract(const Duration(hours: 12)),
      clampedEnd,
    );
    for (final p in sleepPoints) {
      final key = dayKeyOf(p.dateTo);
      final mins = p.dateTo.difference(p.dateFrom).inMinutes;
      if (mins > 0 && sleepByDay.containsKey(key)) {
        sleepByDay[key] = (sleepByDay[key] ?? 0) + (mins / 60.0);
      }
    }

    final waterPoints = await safeQuery(
      hc.HealthDataType.WATER,
      startDay,
      clampedEnd,
    );
    for (final p in waterPoints) {
      final key = dayKeyOf(p.dateFrom);
      final val = _numericValue(p);
      if (val != null && val > 0 && waterByDay.containsKey(key)) {
        waterByDay[key] = (waterByDay[key] ?? 0) + val;
      }
    }

    return [
      for (final d in dayKeys)
        HealthDaySummary(
          date: d,
          steps: stepsByDay[d] ?? 0,
          activeCaloriesKcal: kcalByDay[d] ?? 0,
          distanceMeters: distByDay[d] ?? 0,
          sleepHours: sleepByDay[d] ?? 0,
          waterLiters: waterByDay[d] ?? 0,
        ),
    ];
  }

  Future<HealthDailySnapshot> fetchDailySnapshot({DateTime? date}) async {
    final target = date ?? DateTime.now();
    final startOfDay = DateTime(target.year, target.month, target.day);
    final endOfDay = startOfDay
        .add(const Duration(days: 1))
        .subtract(const Duration(milliseconds: 1));
    final now = DateTime.now();
    final queryEnd = endOfDay.isAfter(now) ? now : endOfDay;

    var steps = 0;
    var activeKcal = 0.0;
    var distanceMeters = 0.0;
    double? avgHr;
    double? lastHr;
    var sleepHours = 0.0;
    double? latestWeightKg;
    var waterLiters = 0.0;
    final workouts = <HealthExternalWorkout>[];
    final sources = <String>{};

    if (kIsWeb) {
      return HealthDailySnapshot(
        steps: 0,
        activeCaloriesKcal: 0,
        distanceMeters: 0,
        sleepHours: 0,
        waterLiters: 0,
        recentWorkouts: const [],
        detectedSources: const [],
        syncedAt: DateTime.now(),
      );
    }

    await _health.configure();

    try {
      steps = await _health.getTotalStepsInInterval(startOfDay, queryEnd) ?? 0;
    } catch (_) {}

    Future<List<hc.HealthDataPoint>> safeQuery(
      hc.HealthDataType type,
      DateTime from,
      DateTime to,
    ) async {
      try {
        return await _health.getHealthDataFromTypes(
          types: [type],
          startTime: from,
          endTime: to,
        );
      } catch (_) {
        return const [];
      }
    }

    void collectSource(hc.HealthDataPoint point) {
      final friendly = friendlySourceName(point.sourceName);
      if (friendly.isNotEmpty) sources.add(friendly);
    }

    final kcalPoints = await safeQuery(
      hc.HealthDataType.ACTIVE_ENERGY_BURNED,
      startOfDay,
      queryEnd,
    );
    for (final p in kcalPoints) {
      collectSource(p);
      final val = _numericValue(p);
      if (val != null && val > 0) activeKcal += val;
    }

    final distPoints = await safeQuery(
      hc.HealthDataType.DISTANCE_DELTA,
      startOfDay,
      queryEnd,
    );
    for (final p in distPoints) {
      collectSource(p);
      final val = _numericValue(p);
      if (val != null && val > 0) distanceMeters += val;
    }

    final hrPoints = await safeQuery(
      hc.HealthDataType.HEART_RATE,
      startOfDay,
      queryEnd,
    );
    if (hrPoints.isNotEmpty) {
      hrPoints.sort((a, b) => a.dateTo.compareTo(b.dateTo));
      final values = <double>[];
      for (final p in hrPoints) {
        collectSource(p);
        final val = _numericValue(p);
        if (val != null && val > 25 && val < 240) values.add(val);
      }
      if (values.isNotEmpty) {
        avgHr = values.reduce((a, b) => a + b) / values.length;
        lastHr = values.last;
      }
    }

    final sleepPoints = await safeQuery(
      hc.HealthDataType.SLEEP_SESSION,
      startOfDay.subtract(const Duration(hours: 12)),
      queryEnd,
    );
    for (final p in sleepPoints) {
      collectSource(p);
      final mins = p.dateTo.difference(p.dateFrom).inMinutes;
      if (mins > 0) sleepHours += mins / 60.0;
    }

    final weightPoints = await safeQuery(
      hc.HealthDataType.WEIGHT,
      queryEnd.subtract(const Duration(days: 30)),
      queryEnd,
    );
    if (weightPoints.isNotEmpty) {
      weightPoints.sort((a, b) => a.dateTo.compareTo(b.dateTo));
      collectSource(weightPoints.last);
      latestWeightKg = _numericValue(weightPoints.last);
    }

    final waterPoints = await safeQuery(
      hc.HealthDataType.WATER,
      startOfDay,
      queryEnd,
    );
    for (final p in waterPoints) {
      collectSource(p);
      final val = _numericValue(p);
      if (val != null && val > 0) waterLiters += val;
    }

    final workoutPoints = await safeQuery(
      hc.HealthDataType.WORKOUT,
      startOfDay.subtract(const Duration(days: 6)),
      queryEnd,
    );
    workoutPoints.sort((a, b) => b.dateFrom.compareTo(a.dateFrom));
    for (final p in workoutPoints.take(10)) {
      collectSource(p);
      double? burned;
      String title = 'Entrenamiento';
      final value = p.value;
      if (value is hc.WorkoutHealthValue) {
        burned = value.totalEnergyBurned?.toDouble();
        title = _formatWorkoutActivityName(value.workoutActivityType.name);
      }
      workouts.add(
        HealthExternalWorkout(
          title: title,
          start: p.dateFrom,
          end: p.dateTo,
          sourceName: friendlySourceName(p.sourceName),
          caloriesBurned: burned,
        ),
      );
    }

    if (sources.isEmpty && steps > 0) {
      final stepPoints = await safeQuery(
        hc.HealthDataType.STEPS,
        startOfDay,
        queryEnd,
      );
      for (final p in stepPoints.take(5)) {
        collectSource(p);
      }
    }

    return HealthDailySnapshot(
      steps: steps,
      activeCaloriesKcal: activeKcal,
      distanceMeters: distanceMeters,
      avgHeartRateBpm: avgHr,
      lastHeartRateBpm: lastHr,
      sleepHours: sleepHours,
      latestWeightKg: latestWeightKg,
      waterLiters: waterLiters,
      recentWorkouts: workouts,
      detectedSources: sources.toList()..sort(),
      syncedAt: DateTime.now(),
    );
  }

  Future<bool> saveWorkout({
    required DateTime start,
    required DateTime end,
    required String title,
    int? totalEnergyBurned,
  }) async {
    if (kIsWeb) return false;
    try {
      await _health.configure();
      final granted = await _health.hasPermissions(
        _workoutWriteTypes,
        permissions: _workoutWritePerms,
      );
      if (granted != true) return false;
      final safeEnd = end.isAfter(start)
          ? end
          : start.add(const Duration(minutes: 1));
      return await _health.writeWorkoutData(
        activityType: hc.HealthWorkoutActivityType.STRENGTH_TRAINING,
        start: start,
        end: safeEnd,
        title: title,
        totalEnergyBurned: totalEnergyBurned,
        recordingMethod: hc.RecordingMethod.manual,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveMeal({
    required DateTime date,
    required String mealTypeName,
    required String name,
    double? calories,
    double? protein,
    double? carbs,
    double? fat,
  }) async {
    if (kIsWeb) return false;
    try {
      await _health.configure();
      final granted = await _health.hasPermissions(
        _nutritionWriteTypes,
        permissions: _nutritionWritePerms,
      );
      if (granted != true) return false;

      final hcMealType = switch (mealTypeName.toLowerCase()) {
        'breakfast' => hc.MealType.BREAKFAST,
        'lunch' => hc.MealType.LUNCH,
        'dinner' => hc.MealType.DINNER,
        'snack' => hc.MealType.SNACK,
        _ => hc.MealType.UNKNOWN,
      };
      final now = DateTime.now();
      final startTime = DateTime(
        date.year,
        date.month,
        date.day,
        now.hour,
        now.minute,
      );
      final endTime = startTime.add(const Duration(minutes: 15));

      return await _health.writeMeal(
        mealType: hcMealType,
        startTime: startTime,
        endTime: endTime,
        name: name,
        caloriesConsumed: calories,
        protein: protein,
        carbohydrates: carbs,
        fatTotal: fat,
        recordingMethod: hc.RecordingMethod.manual,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveWater({required double liters, DateTime? timestamp}) async {
    if (kIsWeb || !liters.isFinite || liters <= 0) return false;
    try {
      await _health.configure();
      final granted = await _health.hasPermissions(
        _waterWriteTypes,
        permissions: _waterWritePerms,
      );
      if (granted != true) return false;
      final now = timestamp ?? DateTime.now();
      return await _health.writeHealthData(
        value: liters,
        type: hc.HealthDataType.WATER,
        startTime: now,
        endTime: now.add(const Duration(minutes: 1)),
        recordingMethod: hc.RecordingMethod.manual,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> openExternalApp(String packageName) async {
    if (kIsWeb) return false;
    try {
      final opened = await _linksChannel.invokeMethod<bool>('openApp', {
        'packageName': packageName,
      });
      if (opened == true) return true;
      await _linksChannel.invokeMethod('openUrl', {
        'url': 'https://play.google.com/store/apps/details?id=$packageName',
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openHealthConnectSettings() async {
    if (kIsWeb) return false;
    try {
      final opened = await _linksChannel.invokeMethod<bool>(
        'openHealthConnectSettings',
      );
      if (opened == true) return true;
      await _health.installHealthConnect();
      return true;
    } catch (_) {
      return false;
    }
  }

  static double? _numericValue(hc.HealthDataPoint point) {
    final val = point.value;
    if (val is hc.NumericHealthValue) {
      return val.numericValue.toDouble();
    }
    return null;
  }

  static String friendlySourceName(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.isEmpty) return '';
    if (lower.contains('fitness') || lower.contains('google fit')) {
      return 'Google Fit';
    }
    if (lower.contains('fitcloud')) return 'FitCloudPro';
    if (lower.contains('smart_fit_ai') || lower.contains('trackerfit')) {
      return 'TrackerFit';
    }
    if (lower.contains('healthdata') || lower.contains('healthconnect')) {
      return 'Salud de Android';
    }
    if (lower.contains('xiaomi') || lower.contains('mi.health')) {
      return 'Mi Fitness';
    }
    if (lower.contains('samsung') || lower.contains('shealth')) {
      return 'Samsung Health';
    }
    if (lower.startsWith('com.') ||
        lower.startsWith('org.') ||
        lower.startsWith('net.') ||
        lower.contains('.android.')) {
      return '';
    }
    return raw.trim();
  }

  static String _formatWorkoutActivityName(String enumName) {
    switch (enumName.toUpperCase()) {
      case 'STRENGTH_TRAINING':
      case 'TRADITIONAL_STRENGTH_TRAINING':
      case 'FUNCTIONAL_STRENGTH_TRAINING':
        return 'Entrenamiento de fuerza';
      case 'CALISTHENICS':
        return 'Calistenia';
      case 'RUNNING':
        return 'Carrera';
      case 'WALKING':
        return 'Caminata';
      case 'BIKING':
      case 'CYCLING':
        return 'Ciclismo';
      case 'HIGH_INTENSITY_INTERVAL_TRAINING':
        return 'HIIT';
      default:
        final clean = enumName.toLowerCase().replaceAll('_', ' ');
        return clean.isEmpty
            ? 'Entrenamiento'
            : '${clean[0].toUpperCase()}${clean.substring(1)}';
    }
  }
}

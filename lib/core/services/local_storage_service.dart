import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../features/training/models/workout_session_model.dart';
import '../utils/json_compat.dart';

final localStorageProvider = Provider((ref) => LocalStorageService());

class LocalStorageService {
  static const String workoutBoxName = 'workout_sessions';
  static const String routineBoxName = 'user_routines';
  static const String syncQueueBoxName = 'sync_queue';
  static const String sportBoxName = 'sports';
  static const String trainingTypeBoxName = 'training_types';
  static const String muscleGroupBoxName = 'muscle_groups';
  static const String exerciseBoxName = 'exercises';
  static const String templateBoxName = 'workout_templates';
  static const String workoutSummaryBoxName = 'workout_summaries';
  static const String personalRecordBoxName = 'personal_records';
  static const String nutritionConsultationBoxName = 'nutrition_consultations';
  static const String trainingPlanBoxName = 'training_cycle_plans';
  static const String notificationsBoxName = 'notifications';
  static const String pausedWorkoutBoxName = 'paused_workouts';
  static const String exerciseEvidenceBoxName = 'exercise_evidence';
  static const String userProfileBoxName = 'user_profile';

  Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(workoutBoxName);
    await Hive.openBox(routineBoxName);
    await Hive.openBox(syncQueueBoxName);
    await Hive.openBox(sportBoxName);
    await Hive.openBox(trainingTypeBoxName);
    await Hive.openBox(muscleGroupBoxName);
    await Hive.openBox(exerciseBoxName);
    await Hive.openBox(templateBoxName);
    await Hive.openBox(workoutSummaryBoxName);
    await Hive.openBox(personalRecordBoxName);
    await Hive.openBox(nutritionConsultationBoxName);
    await Hive.openBox(trainingPlanBoxName);
    await Hive.openBox(notificationsBoxName);
    await Hive.openBox(pausedWorkoutBoxName);
    await Hive.openBox(exerciseEvidenceBoxName);
    await Hive.openBox(userProfileBoxName);
  }

  Future<void> saveWorkout(WorkoutSessionModel workout) async {
    final box = Hive.box(workoutBoxName);
    final key =
        workout.localId ?? DateTime.now().millisecondsSinceEpoch.toString();

    await box.put(key, toJsonCompatibleMap(workout.toJson()));

    if (workout.syncedAt == null) {
      await _addToSyncQueue('workout', key);
    }
  }

  List<WorkoutSessionModel> getAllWorkouts() {
    final box = Hive.box(workoutBoxName);
    return box.values
        .whereType<Map>()
        .map((e) {
          final jsonMap = toJsonCompatibleMap(Map<String, dynamic>.from(e));
          return WorkoutSessionModel.fromJson(jsonMap);
        })
        .toList();
  }

  Future<void> savePausedWorkout(Map<String, dynamic> draft) async {
    if (!Hive.isBoxOpen(pausedWorkoutBoxName)) return;
    final box = Hive.box(pausedWorkoutBoxName);
    final normalized = toJsonCompatibleMap(draft);
    final sessionMap = normalized['session'] is Map
        ? Map<String, dynamic>.from(normalized['session'] as Map)
        : null;
    final draftId =
        (normalized['draft_id'] as String?)?.trim().isNotEmpty == true
        ? normalized['draft_id'] as String
        : (sessionMap?['local_id'] as String?) ??
              (sessionMap?['id'] as String?) ??
              const Uuid().v4();
    normalized['draft_id'] = draftId;
    normalized['saved_at'] ??= DateTime.now().toIso8601String();
    await box.put(draftId, normalized);
    if (draftId != 'active_draft' && box.containsKey('active_draft')) {
      final legacy = box.get('active_draft');
      if (legacy is Map) {
        final legacySession = legacy['session'];
        final legacyId = legacySession is Map
            ? (legacySession['local_id'] ?? legacySession['id'])
            : null;
        if (legacyId == draftId) {
          await box.delete('active_draft');
        }
      }
    }
  }

  List<Map<String, dynamic>> getPausedWorkouts() {
    if (!Hive.isBoxOpen(pausedWorkoutBoxName)) return const [];
    final box = Hive.box(pausedWorkoutBoxName);
    final list = <Map<String, dynamic>>[];
    for (final key in box.keys) {
      final raw = box.get(key);
      if (raw is! Map) continue;
      final map = toJsonCompatibleMap(Map<String, dynamic>.from(raw));
      if (map['session'] is! Map) continue;
      map['draft_id'] ??= key.toString();
      list.add(map);
    }
    list.sort((a, b) {
      final sa = (a['saved_at'] as String?) ?? '';
      final sb = (b['saved_at'] as String?) ?? '';
      return sb.compareTo(sa);
    });
    return list;
  }

  Map<String, dynamic>? getPausedWorkout() {
    final all = getPausedWorkouts();
    return all.isEmpty ? null : all.first;
  }

  Future<void> deletePausedWorkout(String draftId) async {
    if (!Hive.isBoxOpen(pausedWorkoutBoxName)) return;
    final box = Hive.box(pausedWorkoutBoxName);
    await box.delete(draftId);
    if (box.containsKey('active_draft')) {
      final legacy = box.get('active_draft');
      if (legacy is Map && legacy['draft_id'] == draftId) {
        await box.delete('active_draft');
      }
    }
  }

  Future<void> clearPausedWorkout({String? draftId}) async {
    if (!Hive.isBoxOpen(pausedWorkoutBoxName)) return;
    if (draftId != null) {
      await deletePausedWorkout(draftId);
      return;
    }
    await Hive.box(pausedWorkoutBoxName).delete('active_draft');
  }

  Future<void> saveExerciseEvidence(
    String id,
    Map<String, dynamic> data,
  ) async {
    if (!Hive.isBoxOpen(exerciseEvidenceBoxName)) return;
    await Hive.box(
      exerciseEvidenceBoxName,
    ).put(id, toJsonCompatibleMap(data));
  }

  List<Map<String, dynamic>> getAllExerciseEvidence() {
    if (!Hive.isBoxOpen(exerciseEvidenceBoxName)) return const [];
    return Hive.box(exerciseEvidenceBoxName).values
        .whereType<Map>()
        .map((e) => toJsonCompatibleMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> deleteExerciseEvidence(String id) async {
    if (!Hive.isBoxOpen(exerciseEvidenceBoxName)) return;
    await Hive.box(exerciseEvidenceBoxName).delete(id);
  }

  Future<void> putJson(
    String boxName,
    String key,
    Map<String, dynamic> json,
  ) async {
    final box = Hive.box(boxName);
    await box.put(key, toJsonCompatibleMap(json));
  }

  List<Map<String, dynamic>> getAllJson(String boxName) {
    final box = Hive.box(boxName);
    return box.values
        .whereType<Map>()
        .map((e) => toJsonCompatibleMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> _addToSyncQueue(String type, String id) async {
    final box = Hive.box(syncQueueBoxName);
    await box.put('$type:$id', {
      'type': type,
      'id': id,
      'timestamp': DateTime.now().toIso8601String(),
      'revision': const Uuid().v4(),
    });
  }

  List<Map<String, dynamic>> getSyncQueue() {
    final box = Hive.box(syncQueueBoxName);
    return box.values
        .whereType<Map>()
        .map((e) => toJsonCompatibleMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> enqueueDocument(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    await Hive.box(syncQueueBoxName).put('document:$collection:$id', {
      'type': 'document',
      'collection': collection,
      'id': id,
      'data': toJsonCompatibleMap(data),
      'timestamp': DateTime.now().toIso8601String(),
      'revision': const Uuid().v4(),
    });
  }

  Map<dynamic, Map<String, dynamic>> getSyncEntries() {
    final box = Hive.box(syncQueueBoxName);
    return {
      for (final key in box.keys)
        if (box.get(key) is Map)
          key: toJsonCompatibleMap(Map<String, dynamic>.from(box.get(key) as Map)),
    };
  }

  Future<void> acknowledgeSyncEntry(dynamic key, String? revision) async {
    final box = Hive.box(syncQueueBoxName);
    final current = box.get(key) as Map?;
    if (current != null &&
        (current['revision'] ?? current['timestamp']) == revision) {
      await box.delete(key);
    }
  }

  Future<void> removeFromSyncQueue(int index) async {
    final box = Hive.box(syncQueueBoxName);
    await box.deleteAt(index);
  }

  Future<void> clearSyncQueue() async {
    final box = Hive.box(syncQueueBoxName);
    await box.clear();
  }
}

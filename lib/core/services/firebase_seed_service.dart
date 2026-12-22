import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../features/training/models/exercise_model.dart';
import '../../features/training/models/muscle_group_model.dart';
import '../../features/training/models/sport_model.dart';
import '../../features/training/models/training_type_model.dart';
import '../../features/training/models/workout_template_model.dart';
import '../../features/training/models/workout_routine_model.dart';
import '../../features/training/repositories/seed_data.dart';
import '../../features/training/repositories/training_repository.dart';
import '../utils/json_compat.dart';
import 'local_storage_service.dart';
import '../../features/training/models/workout_session_model.dart';

class FirebaseSeedService {
  static const _seedVersion = '2026_12_calisthenics_ppl6x_v10';
  static const _timeout = Duration(seconds: 5);

  final FirebaseFirestore _firestore;
  final TrainingRepository _trainingRepository;

  FirebaseSeedService(this._firestore, this._trainingRepository);

  Future<void> seedAndSync({required String userId}) async {
    final bundle = buildInitialTrainingSeedBundle();

    await _seedTrainingCatalog(bundle);
    await _seedAchievements();
    await _seedNutritionCatalog(userId);
    await _seedUserStreak(userId);
    await _syncTrainingCatalogToLocal(bundle);
    await syncUserOverridesToLocal(userId);
    await _syncTrainingHistoryToLocal(userId);
  }

  Future<void> _syncTrainingHistoryToLocal(String userId) async {
    final local = LocalStorageService();
    final pending = local.getSyncEntries();
    for (final entry in {
      'training_session_summaries': LocalStorageService.workoutSummaryBoxName,
      'training_personal_records': LocalStorageService.personalRecordBoxName,
    }.entries) {
      try {
        final snapshot = await _firestore
            .collection(entry.key)
            .where('user_id', isEqualTo: userId)
            .limit(500)
            .get()
            .timeout(_timeout);
        for (final doc in snapshot.docs) {
          if (pending.containsKey('document:${entry.key}:${doc.id}')) continue;
          final data = doc.data();
          final key = entry.key == 'training_personal_records'
              ? data['exercise_id'] as String
              : doc.id;
          await local.putJson(entry.value, key, data);
        }
      } catch (_) {
        debugPrint(
          'El historial de ${entry.key} sigue disponible en este dispositivo.',
        );
      }
    }
    try {
      final snapshot = await _firestore
          .collection('workout_sessions')
          .where('user_id', isEqualTo: userId)
          .limit(500)
          .get()
          .timeout(_timeout);
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final localId = data['local_id'] as String? ?? doc.id;
        if (pending.values.any(
          (item) => item['type'] == 'workout' && item['id'] == localId,
        )) {
          continue;
        }
        data['id'] = doc.id;
        data['local_id'] = localId;
        final syncedAt = data['synced_at'];
        data['synced_at'] = syncedAt is Timestamp
            ? syncedAt.toDate().toIso8601String()
            : syncedAt ?? DateTime.now().toIso8601String();
        await local.saveWorkout(WorkoutSessionModel.fromJson(data));
      }
    } catch (_) {
      debugPrint('Las sesiones locales siguen disponibles sin conexión.');
    }
  }

  Future<void> _seedTrainingCatalog(TrainingSeedBundle bundle) async {
    final batch = _firestore.batch();

    for (final sport in bundle.sports) {
      batch.set(
        _firestore.collection('catalog_sports').doc(sport.id),
        toJsonCompatibleMap(sport.toJson()),
        SetOptions(merge: true),
      );
    }
    for (final type in bundle.trainingTypes) {
      batch.set(
        _firestore.collection('catalog_training_types').doc(type.id),
        toJsonCompatibleMap(type.toJson()),
        SetOptions(merge: true),
      );
    }
    for (final muscle in bundle.muscleGroups) {
      batch.set(
        _firestore.collection('catalog_muscle_groups').doc(muscle.id),
        toJsonCompatibleMap(muscle.toJson()),
        SetOptions(merge: true),
      );
    }
    for (final exercise in bundle.exercises) {
      batch.set(
        _firestore.collection('catalog_exercises').doc(exercise.id),
        toJsonCompatibleMap(exercise.toJson()),
        SetOptions(merge: true),
      );
    }
    for (final template in bundle.templates) {
      batch.set(
        _firestore.collection('catalog_workout_templates').doc(template.id),
        toJsonCompatibleMap(template.toJson()),
        SetOptions(merge: true),
      );
    }

    batch.set(
      _firestore.collection('catalog_meta').doc('training_seed'),
      {
        'version': _seedVersion,
        'updated_at': DateTime.now().toIso8601String(),
        'sports_count': bundle.sports.length,
        'training_types_count': bundle.trainingTypes.length,
        'exercises_count': bundle.exercises.length,
        'templates_count': bundle.templates.length,
      },
      SetOptions(merge: true),
    );

    await batch.commit().timeout(_timeout);
  }

  Future<void> _seedAchievements() async {
    final achievements = [
      {
        'id': 'first_session',
        'name': 'Primer cierre',
        'description': 'Completa tu primera sesión de entrenamiento.',
        'icon_path': 'milestone',
        'xp_reward': 25,
      },
      {
        'id': 'consistency_week',
        'name': 'Semana consistente',
        'description': 'Encadena actividad durante 7 días.',
        'icon_path': 'streak',
        'xp_reward': 75,
      },
      {
        'id': 'pr_breaker',
        'name': 'Rompe marcas',
        'description':
            'Registra una nueva marca personal en cualquier ejercicio.',
        'icon_path': 'pr',
        'xp_reward': 50,
      },
    ];

    final batch = _firestore.batch();
    for (final achievement in achievements) {
      batch.set(
        _firestore.collection('achievements').doc(achievement['id']! as String),
        achievement,
        SetOptions(merge: true),
      );
    }
    await batch.commit().timeout(_timeout);
  }

  Future<void> _seedNutritionCatalog(String userId) async {
    final batch = _firestore.batch();
    for (final barcode in [
      '100000000001',
      '100000000002',
      '100000000003',
      '100000000004',
      '100000000005',
      '100000000006',
    ]) {
      batch.delete(_firestore.collection('food_products').doc(barcode));
    }
    for (final suffix in ['breakfast_seed', 'lunch_seed', 'snack_seed']) {
      batch.delete(_firestore.collection('meal_logs').doc('${userId}_$suffix'));
    }

    await batch.commit().timeout(_timeout);
  }

  Future<void> _seedUserStreak(String userId) async {
    final doc = _firestore.collection('user_streaks').doc(userId);
    await _firestore
        .runTransaction((transaction) async {
          final snapshot = await transaction.get(doc);
          if (snapshot.exists) return;
          transaction.set(doc, {
            'user_id': userId,
            'current_streak': 0,
            'max_streak': 0,
            'freeze_items_available': 0,
          });
        })
        .timeout(_timeout);
  }

  Future<void> _syncTrainingCatalogToLocal(TrainingSeedBundle fallback) async {
    try {
      final sportsSnap = await _firestore
          .collection('catalog_sports')
          .get()
          .timeout(_timeout);
      final trainingTypesSnap = await _firestore
          .collection('catalog_training_types')
          .get()
          .timeout(_timeout);
      final musclesSnap = await _firestore
          .collection('catalog_muscle_groups')
          .get()
          .timeout(_timeout);
      final exercisesSnap = await _firestore
          .collection('catalog_exercises')
          .get()
          .timeout(_timeout);
      final templatesSnap = await _firestore
          .collection('catalog_workout_templates')
          .get()
          .timeout(_timeout);

      final sports = sportsSnap.docs.map((doc) => doc.data()).toList();
      final trainingTypes = trainingTypesSnap.docs
          .map((doc) => doc.data())
          .toList();
      final muscles = musclesSnap.docs.map((doc) => doc.data()).toList();
      final exercises = exercisesSnap.docs.map((doc) => doc.data()).toList();
      final templates = templatesSnap.docs.map((doc) => doc.data()).toList();

      if (sports.isEmpty ||
          trainingTypes.isEmpty ||
          muscles.isEmpty ||
          exercises.isEmpty ||
          templates.isEmpty) {
        await _writeLocalFallback(fallback);
        return;
      }

      for (final sport in fallback.sports) {
        final remote = sports.firstWhere(
          (item) => item['id'] == sport.id,
          orElse: () => toJsonCompatibleMap(sport.toJson()),
        );
        await _trainingRepository.saveSport(SportModel.fromJson(remote));
      }
      for (final type in fallback.trainingTypes) {
        final remote = trainingTypes.firstWhere(
          (item) => item['id'] == type.id,
          orElse: () => toJsonCompatibleMap(type.toJson()),
        );
        await _trainingRepository.saveTrainingType(
          TrainingTypeModel.fromJson(remote),
        );
      }
      for (final muscle in fallback.muscleGroups) {
        final remote = muscles.firstWhere(
          (item) => item['id'] == muscle.id,
          orElse: () => toJsonCompatibleMap(muscle.toJson()),
        );
        await _trainingRepository.saveMuscleGroup(
          MuscleGroupModel.fromJson(remote),
        );
      }
      for (final exercise in fallback.exercises) {
        final remote = exercises.firstWhere(
          (item) => item['id'] == exercise.id,
          orElse: () => toJsonCompatibleMap(exercise.toJson()),
        );
        await _trainingRepository.saveExercise(ExerciseModel.fromJson(remote));
      }
      for (final template in fallback.templates) {
        final remote = templates.firstWhere(
          (item) => item['id'] == template.id,
          orElse: () => toJsonCompatibleMap(template.toJson()),
        );
        await _trainingRepository.saveTemplate(
          WorkoutTemplateModel.fromJson(remote),
        );
      }
    } catch (_) {
      await _writeLocalFallback(fallback);
    }
  }

  Future<void> _writeLocalFallback(TrainingSeedBundle bundle) async {
    for (final sport in bundle.sports) {
      await _trainingRepository.saveSport(sport);
    }
    for (final type in bundle.trainingTypes) {
      await _trainingRepository.saveTrainingType(type);
    }
    for (final muscle in bundle.muscleGroups) {
      await _trainingRepository.saveMuscleGroup(muscle);
    }
    for (final exercise in bundle.exercises) {
      await _trainingRepository.saveExercise(exercise);
    }
    for (final template in bundle.templates) {
      await _trainingRepository.saveTemplate(template);
    }
  }

  Future<void> syncUserOverridesToLocal(String userId) async {
    final sportsSnap = await _firestore
        .collection('user_sports')
        .where('user_id', isEqualTo: userId)
        .get()
        .timeout(_timeout);
    for (final doc in sportsSnap.docs) {
      await _trainingRepository.saveSport(SportModel.fromJson(doc.data()));
    }

    final exercisesSnap = await _firestore
        .collection('user_exercises')
        .where('user_id', isEqualTo: userId)
        .get()
        .timeout(_timeout);
    for (final doc in exercisesSnap.docs) {
      await _trainingRepository.saveExercise(
        ExerciseModel.fromJson(doc.data()),
      );
    }

    final templatesSnap = await _firestore
        .collection('user_workout_templates')
        .where('user_id', isEqualTo: userId)
        .get()
        .timeout(_timeout);
    for (final doc in templatesSnap.docs) {
      await _trainingRepository.saveTemplate(
        WorkoutTemplateModel.fromJson(doc.data()),
      );
    }

    final routinesSnap = await _firestore
        .collection('user_routines')
        .where('user_id', isEqualTo: userId)
        .get()
        .timeout(_timeout);
    for (final doc in routinesSnap.docs) {
      await _trainingRepository.saveRoutine(
        WorkoutRoutineModel.fromJson(doc.data()),
      );
    }

    try {
      final draftsSnap = await _firestore
          .collection('user_paused_workouts')
          .where('user_id', isEqualTo: userId)
          .get()
          .timeout(_timeout);
      final local = LocalStorageService();
      for (final doc in draftsSnap.docs) {
        final data = Map<String, dynamic>.from(doc.data());
        data['draft_id'] ??= doc.id;
        await local.savePausedWorkout(data);
      }
    } catch (_) {}
  }
}

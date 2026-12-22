import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/app_auth_service.dart';
import '../../../core/services/gemini_training_service.dart';
import '../../../core/services/local_storage_service.dart';
import '../models/exercise_model.dart';
import '../models/sport_model.dart';
import '../models/training_type_model.dart';
import '../models/workout_day_model.dart';
import '../models/workout_routine_model.dart';
import '../models/workout_template_model.dart';
import '../repositories/training_repository.dart';
import 'periodization_service.dart';

final dictatedRoutineServiceProvider = Provider<DictatedRoutineService>((ref) {
  return DictatedRoutineService(
    ref.watch(trainingRepositoryProvider),
    ref.watch(geminiTrainingCoachProvider),
    ref.watch(periodizationServiceProvider),
    ref.read(localStorageProvider),
    () => ref.read(currentUserIdProvider),
  );
});

class GeneratedRoutineDraft {
  const GeneratedRoutineDraft({
    required this.sport,
    required this.isNewSport,
    required this.newTrainingTypes,
    required this.newExercises,
    required this.template,
    required this.routine,
    required this.totalWeeks,
    required this.distributionLabel,
    required this.generatedByAi,
  });

  final SportModel sport;
  final bool isNewSport;
  final List<TrainingTypeModel> newTrainingTypes;
  final List<ExerciseModel> newExercises;
  final WorkoutTemplateModel template;
  final WorkoutRoutineModel routine;
  final int totalWeeks;
  final String distributionLabel;
  final bool generatedByAi;
}

class DictatedRoutineService {
  DictatedRoutineService(
    this._repo,
    this._coach,
    this._periodization,
    this._localStorage,
    this._getUserId,
  );

  final TrainingRepository _repo;
  final GeminiTrainingCoach _coach;
  final PeriodizationService _periodization;
  final LocalStorageService _localStorage;
  final String? Function() _getUserId;

  static const _weekdayNames = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  Future<GeneratedRoutineDraft> generateDraft(String dictation) async {
    final clean = dictation.trim();
    final sports = _repo.getSports();
    final types = _repo.getTrainingTypes();
    final exercises = _repo.getExercises();
    final muscles = _repo.getMuscleGroups();

    if (_coach.isConfigured) {
      final response = await _coach.generateRoutineFromDictation(
        dictation: clean,
        existingSports: sports
            .map((s) => {'id': s.id, 'name': s.name})
            .toList(),
        existingTypes: types
            .map((t) => {'id': t.id, 'sport_id': t.sportId, 'name': t.name})
            .toList(),
        existingExercises: exercises
            .take(120)
            .map(
              (e) => {
                'id': e.id,
                'sport_id': e.sportId,
                'name': e.name,
                'training_types': e.trainingTypes,
              },
            )
            .toList(),
        existingMuscles: muscles
            .map((m) => {'id': m.id, 'name': m.name})
            .toList(),
      );

      if (!response.containsKey('error') && response['days'] is List) {
        try {
          return parseAiResponse(
            response,
            existingSports: sports,
            existingTypes: types,
            existingExercises: exercises,
            fallbackPrompt: clean,
          );
        } catch (_) {
        }
      }
    }

    return buildFallbackDraft(
      clean,
      existingSports: sports,
      existingTypes: types,
      existingExercises: exercises,
    );
  }

  GeneratedRoutineDraft parseAiResponse(
    Map<String, dynamic> json, {
    required List<SportModel> existingSports,
    required List<TrainingTypeModel> existingTypes,
    required List<ExerciseModel> existingExercises,
    required String fallbackPrompt,
  }) {
    final uuid = const Uuid();
    final sportMap = json['sport'] is Map
        ? Map<String, dynamic>.from(json['sport'] as Map)
        : <String, dynamic>{};
    final rawSportId = (sportMap['id'] as String?)?.trim() ?? '';
    final rawSportName = (sportMap['name'] as String?)?.trim() ?? '';

    final matchedSport = existingSports.where((s) {
      if (rawSportId.isNotEmpty && s.id == rawSportId) return true;
      if (rawSportName.isNotEmpty &&
          _normalize(s.name) == _normalize(rawSportName)) {
        return true;
      }
      return false;
    }).firstOrNull;

    final isNewSport = matchedSport == null;
    final sport =
        matchedSport ??
        SportModel(
          id: rawSportId.isNotEmpty ? rawSportId : 'sport_${uuid.v4()}',
          name: rawSportName.isNotEmpty ? rawSportName : 'Entrenamiento',
          description: (sportMap['description'] as String?)?.trim(),
        );

    final typeIdMap = <String, String>{};
    final newTypes = <TrainingTypeModel>[];
    final rawTypes = (json['training_types'] as List<dynamic>? ?? const []);
    for (final item in rawTypes) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map['id'] as String?)?.trim() ?? '';
      final name = (map['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      final existing = existingTypes.where((t) {
        if (id.isNotEmpty && t.id == id) return true;
        return t.sportId == sport.id && _normalize(t.name) == _normalize(name);
      }).firstOrNull;
      if (existing != null) {
        if (id.isNotEmpty) typeIdMap[id] = existing.id;
      } else {
        final createdId = id.isNotEmpty ? id : 'type_${uuid.v4()}';
        if (id.isNotEmpty) typeIdMap[id] = createdId;
        newTypes.add(
          TrainingTypeModel(
            id: createdId,
            sportId: sport.id,
            name: name,
            description: (map['description'] as String?)?.trim(),
          ),
        );
      }
    }

    String resolveTypeId(String rawId) => typeIdMap[rawId] ?? rawId;

    final exerciseIdMap = <String, String>{};
    final newExercises = <ExerciseModel>[];
    final rawExercises = (json['exercises'] as List<dynamic>? ?? const []);
    for (final item in rawExercises) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map['id'] as String?)?.trim() ?? '';
      final name = (map['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      final existing = existingExercises.where((e) {
        if (id.isNotEmpty && e.id == id) return true;
        return _normalize(e.name) == _normalize(name);
      }).firstOrNull;
      if (existing != null) {
        if (id.isNotEmpty) exerciseIdMap[id] = existing.id;
      } else {
        final createdId = id.isNotEmpty ? id : 'ex_${uuid.v4()}';
        if (id.isNotEmpty) exerciseIdMap[id] = createdId;
        final mappedTypes = (map['training_type_ids'] as List<dynamic>? ?? [])
            .map((e) => resolveTypeId(e.toString()))
            .toList();
        newExercises.add(
          ExerciseModel(
            id: createdId,
            sportId: sport.id,
            name: name,
            description: (map['description'] as String?)?.trim(),
            primaryMuscles: (map['primary_muscles'] as List<dynamic>? ?? [])
                .map((e) => e.toString())
                .toList(),
            trainingTypes: mappedTypes,
          ),
        );
      }
    }

    String resolveExerciseId(String rawId) => exerciseIdMap[rawId] ?? rawId;

    final rawDays = (json['days'] as List<dynamic>? ?? const []);
    final byWeekday = <int, WorkoutDayModel>{};
    final fallbackTypeId = newTypes.isNotEmpty
        ? newTypes.first.id
        : existingTypes
                  .where((t) => t.sportId == sport.id)
                  .firstOrNull
                  ?.id ??
              'type_${sport.id}_general';

    if (newTypes.isEmpty &&
        existingTypes.where((t) => t.sportId == sport.id).isEmpty) {
      newTypes.add(
        TrainingTypeModel(
          id: fallbackTypeId,
          sportId: sport.id,
          name: 'Entrenamiento ${sport.name}',
        ),
      );
    }

    for (final item in rawDays) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final weekday = (map['weekday'] as num?)?.toInt();
      if (weekday == null || weekday < 1 || weekday > 7) continue;
      final isRest = map['is_rest_day'] == true;
      final typeIds = (map['training_type_ids'] as List<dynamic>? ?? const [])
          .map((e) => resolveTypeId(e.toString()))
          .toList();
      final dayExercises = <ExerciseConfigModel>[];
      final rawDayEx = (map['exercises'] as List<dynamic>? ?? const []);
      for (var i = 0; i < rawDayEx.length; i++) {
        final exItem = rawDayEx[i];
        if (exItem is! Map) continue;
        final exMap = Map<String, dynamic>.from(exItem);
        final exId = resolveExerciseId(
          (exMap['exercise_id'] as String?)?.trim() ?? '',
        );
        if (exId.isEmpty) continue;
        final setsCount = ((exMap['sets'] as num?)?.toInt() ?? 3).clamp(1, 10);
        final repsMin = (exMap['reps_min'] as num?)?.toInt();
        final repsMax = (exMap['reps_max'] as num?)?.toInt();
        final rir = (exMap['rir'] as num?)?.toInt();
        final restSeconds = (exMap['rest_seconds'] as num?)?.toInt();
        final durationSeconds = (exMap['duration_seconds'] as num?)?.toInt();
        final prescription = (exMap['prescription'] as String?)?.trim();

        dayExercises.add(
          ExerciseConfigModel(
            exerciseId: exId,
            orderIndex: i,
            prescription: prescription?.isNotEmpty == true
                ? prescription
                : repsMin != null
                ? '$setsCount × $repsMin${repsMax != null && repsMax != repsMin ? '–$repsMax' : ''}'
                : '$setsCount series',
            sets: List.generate(
              setsCount,
              (index) => SetConfigModel(
                setOrder: index + 1,
                targetRepsMin: repsMin,
                targetRepsMax: repsMax ?? repsMin,
                targetRir: rir,
                restSeconds: restSeconds,
                durationSeconds: durationSeconds,
              ),
            ),
          ),
        );
      }

      byWeekday[weekday] = WorkoutDayModel(
        id: 'day_${uuid.v4()}',
        name: (map['name'] as String?)?.trim().isNotEmpty == true
            ? (map['name'] as String).trim()
            : _weekdayNames[weekday - 1],
        weekday: weekday,
        isRestDay: isRest,
        trainingTypeIds: isRest
            ? const []
            : (typeIds.isEmpty ? [fallbackTypeId] : typeIds),
        exercises: isRest ? const [] : dayExercises,
      );
    }

    final days = List.generate(7, (index) {
      final weekday = index + 1;
      return byWeekday[weekday] ??
          WorkoutDayModel(
            id: 'day_${uuid.v4()}',
            name: '${_weekdayNames[index]}: Descanso',
            weekday: weekday,
            isRestDay: true,
          );
    });

    final routineName =
        (json['routine_name'] as String?)?.trim().isNotEmpty == true
        ? (json['routine_name'] as String).trim()
        : '${sport.name} personalizado';
    final description = (json['description'] as String?)?.trim().isNotEmpty == true
        ? (json['description'] as String).trim()
        : fallbackPrompt;
    final totalWeeks = ((json['total_weeks'] as num?)?.toInt() ?? 8).clamp(
      4,
      16,
    );
    final activeDaysCount = days.where((d) => !d.isRestDay).length;
    final distributionLabel =
        (json['distribution_label'] as String?)?.trim().isNotEmpty == true
        ? (json['distribution_label'] as String).trim()
        : '$activeDaysCount sesiones por semana';

    final templateId = 'tpl_dictated_${uuid.v4()}';
    final template = WorkoutTemplateModel(
      id: templateId,
      name: routineName,
      description: description,
      sportId: sport.id,
      sportIds: [sport.id],
      days: days,
    );
    final routine = WorkoutRoutineModel.fromTemplate(
      id: 'routine_${uuid.v4()}',
      template: template,
    );

    return GeneratedRoutineDraft(
      sport: sport,
      isNewSport: isNewSport,
      newTrainingTypes: newTypes,
      newExercises: newExercises,
      template: template,
      routine: routine,
      totalWeeks: totalWeeks,
      distributionLabel: distributionLabel,
      generatedByAi: true,
    );
  }

  GeneratedRoutineDraft buildFallbackDraft(
    String dictation, {
    required List<SportModel> existingSports,
    required List<TrainingTypeModel> existingTypes,
    required List<ExerciseModel> existingExercises,
  }) {
    final uuid = const Uuid();
    final lower = _normalize(dictation);

    SportModel? sport;
    if (lower.contains('calisten')) {
      sport = existingSports
          .where((s) => _normalize(s.name).contains('calisten'))
          .firstOrNull;
    } else if (lower.contains('box')) {
      sport = existingSports
          .where((s) => _normalize(s.name).contains('box'))
          .firstOrNull;
    } else if (lower.contains('karate')) {
      sport = existingSports
          .where((s) => _normalize(s.name).contains('karate'))
          .firstOrNull;
    } else if (lower.contains('judo')) {
      sport = existingSports
          .where((s) => _normalize(s.name).contains('judo'))
          .firstOrNull;
    } else if (lower.contains('run') || lower.contains('correr')) {
      sport = existingSports
          .where((s) => _normalize(s.name).contains('run'))
          .firstOrNull;
    } else if (lower.contains('gimnasio') || lower.contains('gym')) {
      sport = existingSports
          .where((s) => _normalize(s.name).contains('gimnasio'))
          .firstOrNull;
    }

    final isNewSport = sport == null && lower.contains('calisten');
    final resolvedSport =
        sport ??
        (isNewSport
            ? const SportModel(
                id: 'sport_calisthenics',
                name: 'Calistenia',
                iconName: 'accessibility_new',
                description: 'Entrenamiento con peso corporal y progresiones.',
              )
            : existingSports.firstOrNull ??
                  const SportModel(id: 'sport_custom', name: 'Entrenamiento'));

    final sportTypes = existingTypes
        .where((t) => t.sportId == resolvedSport.id)
        .toList();
    final newTypes = <TrainingTypeModel>[];

    TrainingTypeModel ensureType(String keyword, String fallbackName) {
      final found = sportTypes
          .where((t) => _normalize(t.name).contains(keyword))
          .firstOrNull;
      if (found != null) return found;
      final created = TrainingTypeModel(
        id: 'type_${resolvedSport.id}_${keyword}_${uuid.v4().substring(0, 6)}',
        sportId: resolvedSport.id,
        name: fallbackName,
      );
      sportTypes.add(created);
      newTypes.add(created);
      return created;
    }

    final isPpl =
        lower.contains('push') ||
        lower.contains('pull') ||
        lower.contains('ppl') ||
        lower.contains('empuje');
    final startsSunday = lower.contains('domingo');

    final days = <WorkoutDayModel>[];
    String routineName;
    String distributionLabel;

    if (isPpl) {
      final pushType = ensureType('push', '${resolvedSport.name} Push');
      final pullType = ensureType('pull', '${resolvedSport.name} Pull');
      final legsType = ensureType('legs', '${resolvedSport.name} Legs');

      List<ExerciseConfigModel> pickFor(String typeId) {
        final matching = existingExercises
            .where((e) => e.trainingTypes.contains(typeId))
            .take(4)
            .toList();
        return List.generate(
          matching.length,
          (i) => ExerciseConfigModel(
            exerciseId: matching[i].id,
            orderIndex: i,
            prescription: '4 × 8–12',
            sets: List.generate(
              4,
              (s) => SetConfigModel(
                setOrder: s + 1,
                targetRepsMin: 8,
                targetRepsMax: 12,
              ),
            ),
          ),
        );
      }

      final schedule = startsSunday
          ? {
              7: ('Push', pushType.id),
              1: ('Pull', pullType.id),
              2: ('Legs', legsType.id),
              3: null, // Miércoles descanso
              4: ('Push', pushType.id),
              5: ('Pull', pullType.id),
              6: ('Legs', legsType.id),
            }
          : {
              1: ('Push', pushType.id),
              2: ('Pull', pullType.id),
              3: ('Legs', legsType.id),
              4: null,
              5: ('Push', pushType.id),
              6: ('Pull', pullType.id),
              7: ('Legs', legsType.id),
            };

      for (var w = 1; w <= 7; w++) {
        final entry = schedule[w];
        if (entry == null) {
          days.add(
            WorkoutDayModel(
              id: 'day_${uuid.v4()}',
              name: '${_weekdayNames[w - 1]}: Descanso',
              weekday: w,
              isRestDay: true,
            ),
          );
        } else {
          days.add(
            WorkoutDayModel(
              id: 'day_${uuid.v4()}',
              name: '${_weekdayNames[w - 1]}: ${entry.$1}',
              weekday: w,
              isRestDay: false,
              trainingTypeIds: [entry.$2],
              exercises: pickFor(entry.$2),
            ),
          );
        }
      }

      routineName = startsSunday
          ? '${resolvedSport.name} Push Pull Legs (desde Domingo)'
          : '${resolvedSport.name} Push Pull Legs';
      distributionLabel = startsSunday
          ? 'Push / Pull / Legs (desde Domingo)'
          : 'Push / Pull / Legs';
    } else {
      final baseType = sportTypes.isNotEmpty
          ? sportTypes.first
          : ensureType('general', '${resolvedSport.name} General');
      final activeWeekdays = <int>{};
      for (var i = 0; i < _weekdayNames.length; i++) {
        if (lower.contains(_normalize(_weekdayNames[i]))) {
          activeWeekdays.add(i + 1);
        }
      }
      if (activeWeekdays.isEmpty) {
        activeWeekdays.addAll(startsSunday ? [7, 2, 4] : [1, 3, 5]);
      }
      final baseExercises = existingExercises
          .where((e) => e.sportId == resolvedSport.id)
          .take(4)
          .toList();

      for (var w = 1; w <= 7; w++) {
        final active = activeWeekdays.contains(w);
        days.add(
          WorkoutDayModel(
            id: 'day_${uuid.v4()}',
            name: active
                ? '${_weekdayNames[w - 1]}: ${resolvedSport.name}'
                : '${_weekdayNames[w - 1]}: Descanso',
            weekday: w,
            isRestDay: !active,
            trainingTypeIds: active ? [baseType.id] : const [],
            exercises: active
                ? List.generate(
                    baseExercises.length,
                    (i) => ExerciseConfigModel(
                      exerciseId: baseExercises[i].id,
                      orderIndex: i,
                      prescription: '3 × 10–12',
                      sets: List.generate(
                        3,
                        (s) => SetConfigModel(
                          setOrder: s + 1,
                          targetRepsMin: 10,
                          targetRepsMax: 12,
                        ),
                      ),
                    ),
                  )
                : const [],
          ),
        );
      }
      routineName = 'Rutina de ${resolvedSport.name}';
      distributionLabel = '${activeWeekdays.length} sesiones por semana';
    }

    final template = WorkoutTemplateModel(
      id: 'tpl_dictated_${uuid.v4()}',
      name: routineName,
      description: dictation,
      sportId: resolvedSport.id,
      sportIds: [resolvedSport.id],
      days: days,
    );
    final routine = WorkoutRoutineModel.fromTemplate(
      id: 'routine_${uuid.v4()}',
      template: template,
    );

    return GeneratedRoutineDraft(
      sport: resolvedSport,
      isNewSport: isNewSport,
      newTrainingTypes: newTypes,
      newExercises: const [],
      template: template,
      routine: routine,
      totalWeeks: 8,
      distributionLabel: distributionLabel,
      generatedByAi: false,
    );
  }

  Future<WorkoutRoutineModel> saveDraft(
    GeneratedRoutineDraft draft, {
    bool saveAsTemplate = true,
    bool activateAsPlan = true,
  }) async {
    final userId = _getUserId();

    if (draft.isNewSport) {
      await _repo.saveSport(draft.sport);
      if (userId != null && userId.isNotEmpty) {
        await _localStorage.enqueueDocument(
          'catalog_sports',
          draft.sport.id,
          draft.sport.toJson(),
        );
      }
    }

    for (final type in draft.newTrainingTypes) {
      await _repo.saveTrainingType(type);
      if (userId != null && userId.isNotEmpty) {
        await _localStorage.enqueueDocument(
          'catalog_training_types',
          type.id,
          type.toJson(),
        );
      }
    }

    for (final exercise in draft.newExercises) {
      await _repo.saveExercise(exercise);
      if (userId != null && userId.isNotEmpty) {
        await _localStorage.enqueueDocument(
          'catalog_exercises',
          exercise.id,
          exercise.toJson(),
        );
      }
    }

    if (saveAsTemplate) {
      await _repo.saveTemplate(draft.template);
      if (userId != null && userId.isNotEmpty) {
        await _localStorage.enqueueDocument(
          'user_workout_templates',
          draft.template.id,
          {...draft.template.toJson(), 'user_id': userId},
        );
      }
    }

    await _repo.saveRoutine(draft.routine);
    if (userId != null && userId.isNotEmpty) {
      await _localStorage.enqueueDocument('user_routines', draft.routine.id, {
        ...draft.routine.toJson(),
        'user_id': userId,
      });
    }

    if (activateAsPlan && userId != null && userId.isNotEmpty) {
      final existingPlan = await _periodization.getActivePlan(userId: userId);
      if (existingPlan != null) {
        await _periodization.addRoutine(
          existingPlan,
          draft.routine.toSessionTemplate(),
        );
      } else {
        await _periodization.generateAndSavePlan(
          userId: userId,
          sport: draft.sport,
          template: draft.routine.toSessionTemplate(),
          goal: draft.routine.description ?? draft.routine.name,
          totalWeeks: draft.totalWeeks,
          distributionLabel: draft.distributionLabel,
        );
      }
    }

    return draft.routine;
  }

  String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .trim();
  }
}

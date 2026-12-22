import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'package:uuid/uuid.dart';
import '../models/workout_session_model.dart';
import '../models/workout_day_model.dart';
import '../models/training_progress_models.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../core/services/sync_controller.dart';
import '../../../core/utils/json_compat.dart';
import '../services/training_progress_service.dart';

const String _pausedWorkoutsCollection = 'user_paused_workouts';

Future<void> _upsertRemotePausedDraft(
  String draftId,
  Map<String, dynamic> payload,
) async {
  try {
    if (Firebase.apps.isEmpty) return;
    await FirebaseFirestore.instance
        .collection(_pausedWorkoutsCollection)
        .doc(draftId)
        .set(toJsonCompatibleMap(payload), SetOptions(merge: true));
  } catch (_) {}
}

Future<void> _deleteRemotePausedDraft(String draftId) async {
  try {
    if (Firebase.apps.isEmpty) return;
    await FirebaseFirestore.instance
        .collection(_pausedWorkoutsCollection)
        .doc(draftId)
        .delete();
  } catch (_) {}
}

final workoutSessionProvider =
    StateNotifierProvider<WorkoutSessionNotifier, WorkoutSessionModel?>((ref) {
      final localStorage = ref.watch(localStorageProvider);
      final progressService = ref.watch(trainingProgressServiceProvider);
      return WorkoutSessionNotifier(
        localStorage,
        progressService,
        onCompleted: () =>
            unawaited(ref.read(syncControllerProvider).syncPendingData()),
        onDraftChanged: (draftId, payload) =>
            unawaited(_upsertRemotePausedDraft(draftId, payload)),
        onDraftDeleted: (draftId) =>
            unawaited(_deleteRemotePausedDraft(draftId)),
      );
    });

class WorkoutSessionNotifier extends StateNotifier<WorkoutSessionModel?> {
  final LocalStorageService _localStorage;
  final TrainingProgressService _progressService;
  final void Function()? onCompleted;
  final void Function(String draftId, Map<String, dynamic> payload)?
  onDraftChanged;
  final void Function(String draftId)? onDraftDeleted;

  WorkoutDayModel? _activeDay;
  String? _activeRoutineName;
  String? _resumedDraftId;
  Timer? _remoteDraftDebounce;
  final Map<String, Map<int, String>> _setVariations = {};
  final Map<String, String> _supersetGroups = {}; // exerciseLogId -> 'A', 'B'...

  WorkoutDayModel? get activeDay => _activeDay;
  String? get activeRoutineName => _activeRoutineName;
  String? get resumedDraftId => _resumedDraftId;

  String? supersetGroupFor(String exerciseLogId) =>
      _supersetGroups[exerciseLogId];

  List<int> supersetMemberIndices(String exerciseLogId) {
    final group = _supersetGroups[exerciseLogId];
    final current = state;
    if (group == null || current == null) return const [];
    final indices = <int>[];
    for (var i = 0; i < current.exercises.length; i++) {
      if (_supersetGroups[current.exercises[i].id] == group) {
        indices.add(i);
      }
    }
    return indices;
  }

  void linkSuperset(String exerciseLogIdA, String exerciseLogIdB) {
    if (exerciseLogIdA == exerciseLogIdB) return;
    final existingGroup =
        _supersetGroups[exerciseLogIdA] ?? _supersetGroups[exerciseLogIdB];
    String group = existingGroup ?? 'A';
    if (existingGroup == null) {
      final used = _supersetGroups.values.toSet();
      const letters = ['A', 'B', 'C', 'D', 'E', 'F'];
      group = letters.firstWhere((l) => !used.contains(l), orElse: () => 'S');
    }
    _supersetGroups[exerciseLogIdA] = group;
    _supersetGroups[exerciseLogIdB] = group;
    if (state != null) {
      state = state!.copyWith();
      _autoSaveDraft();
    }
  }

  void unlinkSuperset(String exerciseLogId) {
    final group = _supersetGroups.remove(exerciseLogId);
    if (group != null) {
      final remaining = _supersetGroups.entries
          .where((e) => e.value == group)
          .map((e) => e.key)
          .toList();
      if (remaining.length <= 1) {
        for (final key in remaining) {
          _supersetGroups.remove(key);
        }
      }
    }
    if (state != null) {
      state = state!.copyWith();
      _autoSaveDraft();
    }
  }

  String? variationForSet(String exerciseLogId, int setIndex) =>
      _setVariations[exerciseLogId]?[setIndex];

  void setVariationForSet(
    String exerciseLogId,
    int setIndex,
    String? variation,
  ) {
    final clean = variation?.trim();
    final map = _setVariations.putIfAbsent(exerciseLogId, () => {});
    if (clean == null || clean.isEmpty) {
      map.remove(setIndex);
    } else {
      map[setIndex] = clean;
    }
    if (state != null) {
      state = state!.copyWith();
      _autoSaveDraft();
    }
  }

  WorkoutSessionNotifier(
    this._localStorage,
    this._progressService, {
    this.onCompleted,
    this.onDraftChanged,
    this.onDraftDeleted,
  }) : super(null);

  @override
  void dispose() {
    _remoteDraftDebounce?.cancel();
    super.dispose();
  }

  Map<String, dynamic>? _buildDraftPayload({
    WorkoutDayModel? dayOverride,
    String? routineNameOverride,
  }) {
    final current = state;
    if (current == null) return null;
    final draftId = _resumedDraftId ?? current.localId ?? current.id;
    if (draftId == null || draftId.isEmpty) return null;
    _resumedDraftId = draftId;
    final day =
        dayOverride ??
        _activeDay ??
        WorkoutDayModel(
          id: current.workoutDayId ?? 'active_day',
          name: routineNameOverride ?? _activeRoutineName ?? current.name ?? 'Sesión',
          exercises: current.exercises
              .map(
                (e) => ExerciseConfigModel(
                  exerciseId: e.exerciseId,
                  orderIndex: e.orderIndex,
                ),
              )
              .toList(),
        );
    return toJsonCompatibleMap({
      'draft_id': draftId,
      'user_id': current.userId,
      'session': current.toJson(),
      'day': day.toJson(),
      'routine_name':
          routineNameOverride ?? _activeRoutineName ?? current.name ?? 'Sesión',
      'saved_at': DateTime.now().toIso8601String(),
    });
  }

  void _autoSaveDraft({bool immediateRemote = false}) {
    final payload = _buildDraftPayload();
    if (payload == null) return;
    final draftId = payload['draft_id'] as String;
    unawaited(_localStorage.savePausedWorkout(payload));
    if (onDraftChanged == null) return;
    _remoteDraftDebounce?.cancel();
    if (immediateRemote) {
      onDraftChanged!(draftId, payload);
    } else {
      _remoteDraftDebounce = Timer(const Duration(milliseconds: 1200), () {
        onDraftChanged?.call(draftId, payload);
      });
    }
  }

  void startWorkout(
    String routineId,
    String workoutDayId,
    String name,
    String userId,
    List<ExerciseConfigModel> exerciseConfigs, {
    WorkoutDayModel? day,
  }) {
    final localId = const Uuid().v4();
    _activeDay = day;
    _activeRoutineName = name;
    _resumedDraftId = localId;
    _setVariations.clear();
    _supersetGroups.clear();
    state = WorkoutSessionModel(
      id: const Uuid().v4(),
      localId: localId,
      userId: userId,
      routineId: routineId,
      workoutDayId: workoutDayId,
      name: name,
      startTime: DateTime.now(),
      exercises: _logsFor(exerciseConfigs, 0),
    );
    _autoSaveDraft(immediateRemote: true);
  }

  void resumeFromPausedDraft(
    Map<String, dynamic> draft, {
    required bool separateSession,
  }) {
    final savedSession = WorkoutSessionModel.fromJson(
      toJsonCompatibleMap(Map<String, dynamic>.from(draft['session'] as Map)),
    );
    final savedDay = draft['day'] is Map
        ? WorkoutDayModel.fromJson(
            toJsonCompatibleMap(Map<String, dynamic>.from(draft['day'] as Map)),
          )
        : null;
    final routineName =
        (draft['routine_name'] as String?) ?? savedSession.name ?? 'Sesión';
    _activeDay = savedDay;
    _activeRoutineName = routineName;
    _resumedDraftId =
        (draft['draft_id'] as String?) ?? savedSession.localId ?? savedSession.id;

    if (!separateSession) {
      state = savedSession;
      _autoSaveDraft();
      return;
    }

    final remainingExercises = <ExerciseLogModel>[];
    for (final ex in savedSession.exercises) {
      final pendingSets = ex.sets.where((s) => !s.isCompleted).toList();
      if (pendingSets.isEmpty) continue;
      remainingExercises.add(
        ex.copyWith(
          id: const Uuid().v4(),
          orderIndex: remainingExercises.length,
          sets: [
            for (final (i, s) in pendingSets.indexed)
              s.copyWith(
                setOrder: s.isWarmup ? 0 : i + 1,
                isCompleted: false,
              ),
          ],
        ),
      );
    }

    final separateLocalId = const Uuid().v4();
    _resumedDraftId = separateLocalId;
    state = WorkoutSessionModel(
      id: const Uuid().v4(),
      localId: separateLocalId,
      userId: savedSession.userId,
      routineId: savedSession.routineId,
      workoutDayId: savedSession.workoutDayId,
      name: '$routineName (continuación)',
      startTime: DateTime.now(),
      exercises: remainingExercises.isEmpty
          ? savedSession.exercises
          : remainingExercises,
    );
    _autoSaveDraft(immediateRemote: true);
  }

  Future<void> saveAndPauseWorkout({
    required WorkoutDayModel day,
    required String routineName,
  }) async {
    final current = state;
    if (current == null) return;
    _remoteDraftDebounce?.cancel();
    final payload = _buildDraftPayload(
      dayOverride: day,
      routineNameOverride: routineName,
    );
    if (payload != null) {
      final draftId = payload['draft_id'] as String;
      await _localStorage.savePausedWorkout(payload);
      onDraftChanged?.call(draftId, payload);
    }
    _activeDay = null;
    _activeRoutineName = null;
    _resumedDraftId = null;
    state = null;
  }

  /// Guarda de forma segura la sesión activa en curso como borrador pausado
  /// antes de iniciar otra sesión para nunca perder progreso.
  Future<void> pauseCurrentIfActive() async {
    final current = state;
    if (current == null) return;
    final day =
        _activeDay ??
        WorkoutDayModel(
          id: current.workoutDayId ?? 'paused_day',
          name: _activeRoutineName ?? current.name ?? 'Sesión',
          exercises: current.exercises
              .map(
                (e) => ExerciseConfigModel(
                  exerciseId: e.exerciseId,
                  orderIndex: e.orderIndex,
                ),
              )
              .toList(),
        );
    await saveAndPauseWorkout(
      day: day,
      routineName: _activeRoutineName ?? current.name ?? 'Sesión',
    );
  }

  void discardWorkout() {
    _remoteDraftDebounce?.cancel();
    final draftToDelete = _resumedDraftId ?? state?.localId ?? state?.id;
    _activeDay = null;
    _activeRoutineName = null;
    _resumedDraftId = null;
    _setVariations.clear();
    _supersetGroups.clear();
    state = null;
    if (draftToDelete != null && draftToDelete.isNotEmpty) {
      unawaited(_localStorage.deletePausedWorkout(draftToDelete));
      onDraftDeleted?.call(draftToDelete);
    }
  }

  List<ExerciseLogModel> _logsFor(
    List<ExerciseConfigModel> configs,
    int offset,
  ) => [
    for (final (index, config) in configs.indexed)
      ExerciseLogModel(
        id: const Uuid().v4(),
        exerciseId: config.exerciseId,
        orderIndex: offset + index,
        sets: config.sets.isEmpty
            ? [const SetLogModel(setOrder: 1)]
            : [
                for (final set in config.sets)
                  SetLogModel(
                    setOrder: set.setOrder,
                    reps: set.targetRepsMin ?? set.targetRepsMax,
                  ),
              ],
      ),
  ];

  void appendExercises(List<ExerciseConfigModel> configs) {
    final session = state;
    if (session == null || configs.isEmpty) return;
    state = session.copyWith(
      exercises: [
        ...session.exercises,
        ..._logsFor(configs, session.exercises.length),
      ],
    );
    _autoSaveDraft();
  }

  void addExerciseLog(String exerciseId) =>
      appendExercises([ExerciseConfigModel(exerciseId: exerciseId)]);

  void setExerciseVariation(String exerciseLogId, String? variation) {
    if (state == null) return;
    final clean = variation?.trim();
    final exercises = state!.exercises.map((ex) {
      if (ex.id == exerciseLogId) {
        return ex.copyWith(notes: (clean == null || clean.isEmpty) ? null : clean);
      }
      return ex;
    }).toList();
    state = state!.copyWith(exercises: exercises);
    _autoSaveDraft();
  }

  void replaceExercise(String exerciseLogId, String newExerciseId) {
    if (state == null) return;
    final exercises = state!.exercises.map((ex) {
      if (ex.id == exerciseLogId) {
        return ex.copyWith(exerciseId: newExerciseId, notes: null);
      }
      return ex;
    }).toList();
    state = state!.copyWith(exercises: exercises);
    _autoSaveDraft();
  }

  void addSetToExercise(
    String exerciseLogId, {
    bool isWarmup = false,
    bool isDropSet = false,
    String? variation,
  }) {
    if (state == null) return;
    int? insertedIndex;
    final exercises = state!.exercises.map((ex) {
      if (ex.id == exerciseLogId) {
        final newSets = List<SetLogModel>.from(ex.sets);
        if (isWarmup) {
          final insertAt = newSets.lastIndexWhere((s) => s.isWarmup) + 1;
          newSets.insert(
            insertAt,
            const SetLogModel(setOrder: 0, isWarmup: true),
          );
          insertedIndex = insertAt;
          final existingVars = _setVariations[exerciseLogId];
          if (existingVars != null && existingVars.isNotEmpty) {
            final shifted = <int, String>{};
            for (final entry in existingVars.entries) {
              shifted[entry.key >= insertAt ? entry.key + 1 : entry.key] =
                  entry.value;
            }
            _setVariations[exerciseLogId] = shifted;
          }
          return ex.copyWith(sets: newSets);
        }
        final workingOrders = newSets
            .where((s) => !s.isWarmup)
            .map((s) => s.setOrder);
        final nextOrder = workingOrders.isEmpty
            ? 1
            : workingOrders.reduce((a, b) => a > b ? a : b) + 1;

        insertedIndex = newSets.length;
        newSets.add(
          SetLogModel(
            setOrder: nextOrder,
            isWarmup: false,
            isDropSet: isDropSet,
          ),
        );
        return ex.copyWith(sets: newSets);
      }
      return ex;
    }).toList();
    if (insertedIndex != null &&
        variation != null &&
        variation.trim().isNotEmpty) {
      _setVariations.putIfAbsent(
        exerciseLogId,
        () => {},
      )[insertedIndex!] = variation.trim();
    }
    state = state!.copyWith(exercises: exercises);
    _autoSaveDraft();
  }

  void removeSetFromExercise(String exerciseLogId, int setIndex) {
    if (state == null) return;
    final exercises = state!.exercises.map((ex) {
      if (ex.id == exerciseLogId) {
        if (setIndex < 0 || setIndex >= ex.sets.length || ex.sets.length <= 1) {
          return ex;
        }
        final updated = List<SetLogModel>.from(ex.sets)..removeAt(setIndex);
        var workingNum = 1;
        final renumbered = [
          for (final s in updated)
            s.isWarmup ? s : s.copyWith(setOrder: workingNum++),
        ];
        final existingVars = _setVariations[exerciseLogId];
        if (existingVars != null && existingVars.isNotEmpty) {
          final shifted = <int, String>{};
          for (final entry in existingVars.entries) {
            if (entry.key == setIndex) continue;
            shifted[entry.key > setIndex ? entry.key - 1 : entry.key] =
                entry.value;
          }
          _setVariations[exerciseLogId] = shifted;
        }
        return ex.copyWith(sets: renumbered);
      }
      return ex;
    }).toList();
    state = state!.copyWith(exercises: exercises);
    _autoSaveDraft();
  }

  void updateSetLog(
    String exerciseLogId,
    int setIndex,
    SetLogModel updatedSet,
  ) {
    if (state == null) return;

    final exercises = state!.exercises.map((ex) {
      if (ex.id == exerciseLogId) {
        final newSets = List<SetLogModel>.from(ex.sets);
        if (setIndex < newSets.length) {
          newSets[setIndex] = updatedSet;
        } else {
          newSets.add(updatedSet);
        }
        return ex.copyWith(sets: newSets);
      }
      return ex;
    }).toList();

    state = state!.copyWith(exercises: exercises);
    _autoSaveDraft();
  }

  Future<WorkoutCompletionResult?> endWorkout() async {
    if (state == null) return null;

    _remoteDraftDebounce?.cancel();
    final draftToDelete = _resumedDraftId ?? state!.localId ?? state!.id;
    final finishedWorkout = state!.copyWith(endTime: DateTime.now());
    await _localStorage.saveWorkout(finishedWorkout);
    if (draftToDelete != null && draftToDelete.isNotEmpty) {
      await _localStorage.deletePausedWorkout(draftToDelete);
      onDraftDeleted?.call(draftToDelete);
    }
    final completion = await _progressService.recordCompletedWorkout(
      finishedWorkout,
    );
    _activeDay = null;
    _activeRoutineName = null;
    _resumedDraftId = null;
    state = null;
    onCompleted?.call();
    return completion;
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/local_storage_service.dart';
import '../../../core/utils/json_compat.dart';
import '../models/training_progress_models.dart';
import '../models/workout_session_model.dart';
import 'periodization_service.dart';

final trainingProgressServiceProvider = Provider<TrainingProgressService>((
  ref,
) {
  final localStorage = ref.watch(localStorageProvider);
  final periodizationService = ref.watch(periodizationServiceProvider);
  return TrainingProgressService(
    FirebaseFirestore.instance,
    localStorage,
    periodizationService,
  );
});

class TrainingProgressService {
  final LocalStorageService _localStorage;
  final PeriodizationService _periodizationService;

  static const _summaryCollection = 'training_session_summaries';
  static const _prCollection = 'training_personal_records';

  TrainingProgressService(
    FirebaseFirestore firestore,
    this._localStorage,
    this._periodizationService,
  );

  List<WorkoutSummaryModel> getSummaries() {
    return _localStorage
        .getAllJson(LocalStorageService.workoutSummaryBoxName)
        .map(WorkoutSummaryModel.fromJson)
        .toList()
      ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
  }

  List<PersonalRecordModel> getPersonalRecords() {
    return _localStorage
        .getAllJson(LocalStorageService.personalRecordBoxName)
        .map(PersonalRecordModel.fromJson)
        .toList();
  }

  Future<WorkoutCompletionResult> recordCompletedWorkout(
    WorkoutSessionModel workout,
  ) async {
    final exerciseMetrics = workout.exercises.map((exercise) {
      final completedSets = exercise.sets
          .where((set) => set.isCompleted)
          .toList();
      final totalReps = completedSets.fold<int>(
        0,
        (prev, set) => prev + (set.reps ?? 0),
      );
      final totalVolume = completedSets.fold<double>(
        0,
        (prev, set) => prev + ((set.weightKg ?? 0) * (set.reps ?? 0)),
      );
      final bestWeight = completedSets.fold<double>(
        0,
        (prev, set) => (set.weightKg ?? 0) > prev ? (set.weightKg ?? 0) : prev,
      );

      return ExerciseSessionMetric(
        exerciseId: exercise.exerciseId,
        sets: exercise.sets.length,
        completedSets: completedSets.length,
        reps: totalReps,
        volume: totalVolume,
        bestWeight: bestWeight,
      );
    }).toList();

    final totalSets = exerciseMetrics.fold<int>(0, (prev, e) => prev + e.sets);
    final completedSets = exerciseMetrics.fold<int>(
      0,
      (prev, e) => prev + e.completedSets,
    );
    final totalVolume = exerciseMetrics.fold<double>(
      0,
      (prev, e) => prev + e.volume,
    );
    final bestWeight = exerciseMetrics.fold<double>(
      0,
      (prev, e) => e.bestWeight > prev ? e.bestWeight : prev,
    );

    final summary = WorkoutSummaryModel(
      id: const Uuid().v4(),
      userId: workout.userId,
      workoutId: workout.id ?? workout.localId,
      routineId: workout.routineId,
      workoutDayId: workout.workoutDayId,
      planId: workout.routineId,
      completedAt: workout.endTime ?? DateTime.now(),
      totalExercises: workout.exercises.length,
      totalSets: totalSets,
      completedSets: completedSets,
      totalVolume: totalVolume,
      completionRate: totalSets == 0 ? 0 : completedSets / totalSets,
      bestWeight: bestWeight,
      exerciseMetrics: exerciseMetrics,
      achievedPrExerciseIds: const [],
    );

    final achievedRecords = await _updatePersonalRecords(summary);
    final summaryWithRecords = WorkoutSummaryModel(
      id: summary.id,
      userId: summary.userId,
      workoutId: summary.workoutId,
      routineId: summary.routineId,
      workoutDayId: summary.workoutDayId,
      planId: summary.planId,
      completedAt: summary.completedAt,
      totalExercises: summary.totalExercises,
      totalSets: summary.totalSets,
      completedSets: summary.completedSets,
      totalVolume: summary.totalVolume,
      completionRate: summary.completionRate,
      bestWeight: summary.bestWeight,
      exerciseMetrics: summary.exerciseMetrics,
      achievedPrExerciseIds: achievedRecords.map((e) => e.exerciseId).toList(),
    );

    await _localStorage.putJson(
      LocalStorageService.workoutSummaryBoxName,
      summaryWithRecords.id,
      summaryWithRecords.toJson(),
    );

    await _localStorage.enqueueDocument(
      _summaryCollection,
      summaryWithRecords.id,
      toJsonCompatibleMap(summaryWithRecords.toJson()),
    );

    final recentContext = _RecentTrainingContext.fromSummaries([
      ...getSummaries().where((item) => item.id != summaryWithRecords.id),
      summaryWithRecords,
    ], routineId: workout.routineId);

    final updatedPlan = completedSets == 0
        ? null
        : await _periodizationService.updatePlanProgressFromWorkout(
            workout,
            userId: workout.userId,
            completionRate: summaryWithRecords.completionRate,
            achievedPr: achievedRecords.isNotEmpty,
            recentAverageCompletionRate: recentContext.averageCompletionRate,
            recentPrRate: recentContext.prRate,
            recentVolumeTrend: recentContext.volumeTrend,
            fatigueRiskScore: recentContext.fatigueRiskScore,
          );

    final recommendation =
        updatedPlan?.latestRecommendation ??
        'Registra feedback de fatiga y sueño para que el siguiente ajuste sea más preciso.';

    return WorkoutCompletionResult(
      summary: summaryWithRecords,
      achievedRecords: achievedRecords,
      recommendation: recommendation,
      nextSuggestedWeek: updatedPlan?.currentWeek ?? 1,
      adherenceScore: updatedPlan?.adherenceScore ?? 0,
    );
  }

  Future<List<PersonalRecordModel>> _updatePersonalRecords(
    WorkoutSummaryModel summary,
  ) async {
    final currentRecords = {
      for (final record in getPersonalRecords()) record.exerciseId: record,
    };
    final achieved = <PersonalRecordModel>[];

    for (final metric in summary.exerciseMetrics) {
      if (metric.completedSets == 0) continue;
      final existing = currentRecords[metric.exerciseId];
      final bestReps = metric.reps;
      final nextRecord = PersonalRecordModel(
        id: existing?.id ?? const Uuid().v4(),
        userId: summary.userId,
        exerciseId: metric.exerciseId,
        bestWeight: existing == null || metric.bestWeight > existing.bestWeight
            ? metric.bestWeight
            : existing.bestWeight,
        bestReps: existing == null || bestReps > existing.bestReps
            ? bestReps
            : existing.bestReps,
        bestVolume: existing == null || metric.volume > existing.bestVolume
            ? metric.volume
            : existing.bestVolume,
        updatedAt: DateTime.now(),
        lastSummaryId: summary.id,
      );

      final isImproved =
          existing == null ||
          nextRecord.bestWeight > existing.bestWeight ||
          nextRecord.bestReps > existing.bestReps ||
          nextRecord.bestVolume > existing.bestVolume;

      await _localStorage.putJson(
        LocalStorageService.personalRecordBoxName,
        metric.exerciseId,
        nextRecord.toJson(),
      );

      await _localStorage.enqueueDocument(
        _prCollection,
        '${summary.userId}_${metric.exerciseId}',
        toJsonCompatibleMap(nextRecord.toJson()),
      );

      if (isImproved) {
        achieved.add(nextRecord);
      }
    }

    return achieved;
  }
}

class _RecentTrainingContext {
  final double averageCompletionRate;
  final double prRate;
  final double volumeTrend;
  final double fatigueRiskScore;

  const _RecentTrainingContext({
    required this.averageCompletionRate,
    required this.prRate,
    required this.volumeTrend,
    required this.fatigueRiskScore,
  });

  factory _RecentTrainingContext.fromSummaries(
    List<WorkoutSummaryModel> summaries, {
    String? routineId,
  }) {
    final filtered =
        summaries
            .where(
              (summary) => routineId == null || summary.routineId == routineId,
            )
            .toList()
          ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
    final window = filtered.length <= 4
        ? filtered
        : filtered.sublist(filtered.length - 4);

    if (window.isEmpty) {
      return const _RecentTrainingContext(
        averageCompletionRate: 1,
        prRate: 0,
        volumeTrend: 0,
        fatigueRiskScore: 0,
      );
    }

    final averageCompletionRate =
        window.fold<double>(0, (prev, item) => prev + item.completionRate) /
        window.length;
    final prRate =
        window.fold<double>(
          0,
          (prev, item) =>
              prev + (item.achievedPrExerciseIds.isNotEmpty ? 1 : 0),
        ) /
        window.length;
    final splitIndex = window.length >= 4 ? 2 : 1;
    final leading = window.take(splitIndex).toList();
    final trailing = window.skip(splitIndex).toList();
    final leadingAvgVolume = leading.isEmpty
        ? 0.0
        : leading.fold<double>(0, (prev, item) => prev + item.totalVolume) /
              leading.length;
    final trailingAvgVolume = trailing.isEmpty
        ? leadingAvgVolume
        : trailing.fold<double>(0, (prev, item) => prev + item.totalVolume) /
              trailing.length;
    final volumeTrend = leadingAvgVolume == 0
        ? (trailingAvgVolume > 0 ? 1.0 : 0.0)
        : (trailingAvgVolume - leadingAvgVolume) / leadingAvgVolume;
    final latestCompletion = window.last.completionRate;

    var fatigueRiskScore = 0.0;
    if (averageCompletionRate < 0.75) fatigueRiskScore += 0.35;
    if (latestCompletion < 0.65) fatigueRiskScore += 0.30;
    if (volumeTrend > 0.18) fatigueRiskScore += 0.20;
    if (prRate == 0 && averageCompletionRate < 0.85) fatigueRiskScore += 0.15;

    return _RecentTrainingContext(
      averageCompletionRate: averageCompletionRate,
      prRate: prRate,
      volumeTrend: volumeTrend,
      fatigueRiskScore: fatigueRiskScore.clamp(0.0, 1.0),
    );
  }
}

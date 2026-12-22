class WorkoutSummaryModel {
  final String id;
  final String userId;
  final String? workoutId;
  final String? routineId;
  final String? workoutDayId;
  final String? planId;
  final DateTime completedAt;
  final int totalExercises;
  final int totalSets;
  final int completedSets;
  final double totalVolume;
  final double completionRate;
  final double bestWeight;
  final List<ExerciseSessionMetric> exerciseMetrics;
  final List<String> achievedPrExerciseIds;

  WorkoutSummaryModel({
    required this.id,
    required this.userId,
    required this.workoutId,
    required this.routineId,
    required this.workoutDayId,
    required this.planId,
    required this.completedAt,
    required this.totalExercises,
    required this.totalSets,
    required this.completedSets,
    required this.totalVolume,
    required this.completionRate,
    required this.bestWeight,
    required this.exerciseMetrics,
    required this.achievedPrExerciseIds,
  });

  factory WorkoutSummaryModel.fromJson(Map<String, dynamic> json) {
    return WorkoutSummaryModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      workoutId: json['workout_id'] as String?,
      routineId: json['routine_id'] as String?,
      workoutDayId: json['workout_day_id'] as String?,
      planId: json['plan_id'] as String?,
      completedAt: DateTime.parse(json['completed_at'] as String),
      totalExercises: (json['total_exercises'] as num).toInt(),
      totalSets: (json['total_sets'] as num).toInt(),
      completedSets: (json['completed_sets'] as num).toInt(),
      totalVolume: (json['total_volume'] as num).toDouble(),
      completionRate: (json['completion_rate'] as num).toDouble(),
      bestWeight: (json['best_weight'] as num).toDouble(),
      exerciseMetrics: (json['exercise_metrics'] as List<dynamic>? ?? [])
          .map((e) => ExerciseSessionMetric.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      achievedPrExerciseIds: (json['achieved_pr_exercise_ids'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'workout_id': workoutId,
      'routine_id': routineId,
      'workout_day_id': workoutDayId,
      'plan_id': planId,
      'completed_at': completedAt.toIso8601String(),
      'total_exercises': totalExercises,
      'total_sets': totalSets,
      'completed_sets': completedSets,
      'total_volume': totalVolume,
      'completion_rate': completionRate,
      'best_weight': bestWeight,
      'exercise_metrics': exerciseMetrics.map((e) => e.toJson()).toList(),
      'achieved_pr_exercise_ids': achievedPrExerciseIds,
    };
  }
}

class ExerciseSessionMetric {
  final String exerciseId;
  final int sets;
  final int completedSets;
  final int reps;
  final double volume;
  final double bestWeight;

  ExerciseSessionMetric({
    required this.exerciseId,
    required this.sets,
    required this.completedSets,
    required this.reps,
    required this.volume,
    required this.bestWeight,
  });

  factory ExerciseSessionMetric.fromJson(Map<String, dynamic> json) {
    return ExerciseSessionMetric(
      exerciseId: json['exercise_id'] as String,
      sets: (json['sets'] as num).toInt(),
      completedSets: (json['completed_sets'] as num).toInt(),
      reps: (json['reps'] as num).toInt(),
      volume: (json['volume'] as num).toDouble(),
      bestWeight: (json['best_weight'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'exercise_id': exerciseId,
      'sets': sets,
      'completed_sets': completedSets,
      'reps': reps,
      'volume': volume,
      'best_weight': bestWeight,
    };
  }
}

class PersonalRecordModel {
  final String id;
  final String userId;
  final String exerciseId;
  final double bestWeight;
  final int bestReps;
  final double bestVolume;
  final DateTime updatedAt;
  final String? lastSummaryId;

  PersonalRecordModel({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.bestWeight,
    required this.bestReps,
    required this.bestVolume,
    required this.updatedAt,
    required this.lastSummaryId,
  });

  factory PersonalRecordModel.fromJson(Map<String, dynamic> json) {
    return PersonalRecordModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      exerciseId: json['exercise_id'] as String,
      bestWeight: (json['best_weight'] as num).toDouble(),
      bestReps: (json['best_reps'] as num).toInt(),
      bestVolume: (json['best_volume'] as num).toDouble(),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      lastSummaryId: json['last_summary_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'exercise_id': exerciseId,
      'best_weight': bestWeight,
      'best_reps': bestReps,
      'best_volume': bestVolume,
      'updated_at': updatedAt.toIso8601String(),
      'last_summary_id': lastSummaryId,
    };
  }
}

class WorkoutCompletionResult {
  final WorkoutSummaryModel summary;
  final List<PersonalRecordModel> achievedRecords;
  final String recommendation;
  final int nextSuggestedWeek;
  final double adherenceScore;

  WorkoutCompletionResult({
    required this.summary,
    required this.achievedRecords,
    required this.recommendation,
    required this.nextSuggestedWeek,
    required this.adherenceScore,
  });
}


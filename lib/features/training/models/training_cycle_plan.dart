import 'workout_day_model.dart';

class TrainingCyclePlan {
  final String id;
  final String userId;
  final String sportId;
  final String templateId;
  final List<String> templateIds;
  final String planName;
  final String goal;
  final String distributionLabel;
  final int totalWeeks;
  final DateTime startDate;
  final DateTime endDate;
  final String status;
  final bool generatedByAi;
  final DateTime createdAt;
  final int currentWeek;
  final int expectedSessionsPerWeek;
  final int completedSessionCount;
  final double adherenceScore;
  final DateTime? lastWorkoutAt;
  final String latestRecommendation;
  final List<int> completedMicrocycles;
  final List<MesocyclePlan> mesocycles;
  final List<MicrocyclePlan> microcycles;

  TrainingCyclePlan({
    required this.id,
    required this.userId,
    required this.sportId,
    required this.templateId,
    this.templateIds = const [],
    required this.planName,
    required this.goal,
    required this.distributionLabel,
    required this.totalWeeks,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.generatedByAi,
    required this.createdAt,
    required this.currentWeek,
    required this.expectedSessionsPerWeek,
    required this.completedSessionCount,
    required this.adherenceScore,
    required this.lastWorkoutAt,
    required this.latestRecommendation,
    required this.completedMicrocycles,
    required this.mesocycles,
    required this.microcycles,
  });

  factory TrainingCyclePlan.fromJson(Map<String, dynamic> json) {
    return TrainingCyclePlan(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      sportId: json['sport_id'] as String,
      templateId: json['template_id'] as String,
      templateIds:
          (json['template_ids'] as List<dynamic>?)
              ?.map((item) => item as String)
              .toList() ??
          [json['template_id'] as String],
      planName: json['plan_name'] as String,
      goal: json['goal'] as String,
      distributionLabel: json['distribution_label'] as String,
      totalWeeks: (json['total_weeks'] as num).toInt(),
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      status: (json['status'] as String?) ?? 'active',
      generatedByAi: (json['generated_by_ai'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      currentWeek: (json['current_week'] as num?)?.toInt() ?? 1,
      expectedSessionsPerWeek:
          (json['expected_sessions_per_week'] as num?)?.toInt() ?? 3,
      completedSessionCount:
          (json['completed_session_count'] as num?)?.toInt() ?? 0,
      adherenceScore: (json['adherence_score'] as num?)?.toDouble() ?? 0,
      lastWorkoutAt: json['last_workout_at'] == null
          ? null
          : DateTime.parse(json['last_workout_at'] as String),
      latestRecommendation: (json['latest_recommendation'] as String?) ?? '',
      completedMicrocycles:
          (json['completed_microcycles'] as List<dynamic>? ?? [])
              .map((e) => (e as num).toInt())
              .toList(),
      mesocycles: (json['mesocycles'] as List<dynamic>? ?? [])
          .map(
            (e) => MesocyclePlan.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      microcycles: (json['microcycles'] as List<dynamic>? ?? [])
          .map(
            (e) => MicrocyclePlan.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'sport_id': sportId,
      'template_id': templateId,
      'template_ids': templateIds.isEmpty ? [templateId] : templateIds,
      'plan_name': planName,
      'goal': goal,
      'distribution_label': distributionLabel,
      'total_weeks': totalWeeks,
      'start_date': startDate.toIso8601String(),
      'end_date': endDate.toIso8601String(),
      'status': status,
      'generated_by_ai': generatedByAi,
      'created_at': createdAt.toIso8601String(),
      'current_week': currentWeek,
      'expected_sessions_per_week': expectedSessionsPerWeek,
      'completed_session_count': completedSessionCount,
      'adherence_score': adherenceScore,
      'last_workout_at': lastWorkoutAt?.toIso8601String(),
      'latest_recommendation': latestRecommendation,
      'completed_microcycles': completedMicrocycles,
      'mesocycles': mesocycles.map((e) => e.toJson()).toList(),
      'microcycles': microcycles.map((e) => e.toJson()).toList(),
    };
  }
}

class MesocyclePlan {
  final String id;
  final String name;
  final String focus;
  final int startWeek;
  final int endWeek;
  final double? targetVolume;
  final double? targetIntensity;
  final bool includesDeload;

  MesocyclePlan({
    required this.id,
    required this.name,
    required this.focus,
    required this.startWeek,
    required this.endWeek,
    required this.targetVolume,
    required this.targetIntensity,
    required this.includesDeload,
  });

  factory MesocyclePlan.fromJson(Map<String, dynamic> json) {
    return MesocyclePlan(
      id: json['id'] as String,
      name: json['name'] as String,
      focus: json['focus'] as String,
      startWeek: (json['start_week'] as num).toInt(),
      endWeek: (json['end_week'] as num).toInt(),
      targetVolume: (json['target_volume'] as num?)?.toDouble(),
      targetIntensity: (json['target_intensity'] as num?)?.toDouble(),
      includesDeload: (json['includes_deload'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'focus': focus,
      'start_week': startWeek,
      'end_week': endWeek,
      'target_volume': targetVolume,
      'target_intensity': targetIntensity,
      'includes_deload': includesDeload,
    };
  }
}

class MicrocyclePlan {
  final String id;
  final int weekNumber;
  final String name;
  final String focus;
  final String objectiveSummary;
  final bool isDeload;
  final List<ScheduledWorkoutDay> scheduledDays;

  MicrocyclePlan({
    required this.id,
    required this.weekNumber,
    required this.name,
    required this.focus,
    required this.objectiveSummary,
    required this.isDeload,
    required this.scheduledDays,
  });

  factory MicrocyclePlan.fromJson(Map<String, dynamic> json) {
    return MicrocyclePlan(
      id: json['id'] as String,
      weekNumber: (json['week_number'] as num).toInt(),
      name: json['name'] as String,
      focus: json['focus'] as String,
      objectiveSummary: json['objective_summary'] as String,
      isDeload: (json['is_deload'] as bool?) ?? false,
      scheduledDays: (json['scheduled_days'] as List<dynamic>? ?? [])
          .map(
            (e) => ScheduledWorkoutDay.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'week_number': weekNumber,
      'name': name,
      'focus': focus,
      'objective_summary': objectiveSummary,
      'is_deload': isDeload,
      'scheduled_days': scheduledDays.map((e) => e.toJson()).toList(),
    };
  }
}

class ScheduledWorkoutDay {
  final String? prescriptionRoutineId;
  final List<ExerciseConfigModel>? exercises;
  final String dayName;
  final String workoutDayId;
  final String workoutName;
  final List<String> trainingTypeIds;
  final String prescription;

  ScheduledWorkoutDay({
    this.prescriptionRoutineId,
    this.exercises,
    required this.dayName,
    required this.workoutDayId,
    required this.workoutName,
    required this.trainingTypeIds,
    required this.prescription,
  });

  factory ScheduledWorkoutDay.fromJson(Map<String, dynamic> json) {
    return ScheduledWorkoutDay(
      prescriptionRoutineId: json['prescription_routine_id'] as String?,
      exercises: (json['exercise_configs'] as List?)
          ?.map(
            (item) => ExerciseConfigModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      dayName: json['day_name'] as String,
      workoutDayId: json['workout_day_id'] as String,
      workoutName: json['workout_name'] as String,
      trainingTypeIds: (json['training_type_ids'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
      prescription: json['prescription'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (prescriptionRoutineId != null)
        'prescription_routine_id': prescriptionRoutineId,
      if (exercises != null)
        'exercise_configs': exercises!.map((e) => e.toJson()).toList(),
      'day_name': dayName,
      'workout_day_id': workoutDayId,
      'workout_name': workoutName,
      'training_type_ids': trainingTypeIds,
      'prescription': prescription,
    };
  }
}

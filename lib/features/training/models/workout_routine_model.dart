import 'workout_day_model.dart';
import 'training_cycle_plan.dart';
import 'workout_template_model.dart';

class WorkoutRoutineModel {
  const WorkoutRoutineModel({
    required this.id,
    required this.name,
    required this.sourceTemplateId,
    required this.sportIds,
    required this.days,
    this.description,
  });

  final String id;
  final String name;
  final String sourceTemplateId;
  final List<String> sportIds;
  final List<WorkoutDayModel> days;
  final String? description;

  static final _legacyWeekId = RegExp(r'^(ppl5_.+_)w(0[1-9]|1[0-3])$');
  static String baseIdFor(String id) {
    final match = _legacyWeekId.firstMatch(id);
    return match == null ? id : '${match.group(1)}base';
  }

  bool get isLegacyWeek =>
      sourceTemplateId == 'tpl_gym_push_pull_legs' && baseIdFor(id) != id;

  static List<WorkoutRoutineModel> library(List<WorkoutRoutineModel> stored) {
    final bases = {
      for (final r in stored)
        if (!r.isLegacyWeek) r.id: r,
    };
    for (final r in stored.where(
      (r) => r.isLegacyWeek && r.id.endsWith('_w01'),
    )) {
      final id = baseIdFor(r.id);
      bases.putIfAbsent(
        id,
        () => WorkoutRoutineModel(
          id: id,
          name: 'Upper Lower PPL 5×',
          sourceTemplateId: r.sourceTemplateId,
          sportIds: r.sportIds,
          days: r.days,
        ),
      );
    }
    return bases.values.toList();
  }

  static WorkoutTemplateModel forMicrocycle(
    WorkoutTemplateModel base,
    MicrocyclePlan? week,
  ) {
    if (week == null) return base;
    final prescriptions = week.scheduledDays.where(
      (d) => d.prescriptionRoutineId == base.id && d.exercises != null,
    );
    const weekdays = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    return base.copyWith(
      days: base.days.map((day) {
        final weekday = day.weekday;
        if (weekday == null || weekday < 1 || weekday > 7) return day;
        final p = prescriptions
            .where((p) => p.dayName == weekdays[weekday - 1])
            .firstOrNull;
        return p == null
            ? day
            : day.copyWith(
                id: p.workoutDayId,
                exercises: p.exercises!,
                name: p.workoutName,
              );
      }).toList(),
    );
  }

  factory WorkoutRoutineModel.fromTemplate({
    required String id,
    required WorkoutTemplateModel template,
  }) => WorkoutRoutineModel(
    id: id,
    name: template.name,
    sourceTemplateId: template.id,
    sportIds: template.sportIds.isEmpty
        ? [template.sportId]
        : template.sportIds,
    description: template.description,
    days: template.days,
  );

  factory WorkoutRoutineModel.fromJson(
    Map<String, dynamic> json,
  ) => WorkoutRoutineModel(
    id: json['id'] as String,
    name: json['name'] as String,
    sourceTemplateId: json['source_template_id'] as String,
    sportIds: (json['sport_ids'] as List<dynamic>? ?? const [])
        .map((item) => item as String)
        .toList(),
    description: json['description'] as String?,
    days: (json['days'] as List<dynamic>? ?? const [])
        .map(
          (item) =>
              WorkoutDayModel.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(),
  );

  WorkoutTemplateModel toSessionTemplate() => WorkoutTemplateModel(
    id: id,
    name: name,
    sportId: sportIds.firstOrNull ?? '',
    sportIds: sportIds,
    description: description,
    days: days,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'source_template_id': sourceTemplateId,
    'sport_ids': sportIds,
    'description': description,
    'days': days.map((day) => day.toJson()).toList(),
  };
}

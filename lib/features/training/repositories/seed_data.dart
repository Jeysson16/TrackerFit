import '../models/sport_model.dart';
import '../models/training_type_model.dart';
import '../models/muscle_group_model.dart';
import '../models/exercise_model.dart';
import '../models/workout_template_model.dart';
import '../models/workout_day_model.dart';
import 'training_repository.dart';

class TrainingSeedBundle {
  final List<SportModel> sports;
  final List<TrainingTypeModel> trainingTypes;
  final List<MuscleGroupModel> muscleGroups;
  final List<ExerciseModel> exercises;
  final List<WorkoutTemplateModel> templates;

  const TrainingSeedBundle({
    required this.sports,
    required this.trainingTypes,
    required this.muscleGroups,
    required this.exercises,
    required this.templates,
  });
}

TrainingSeedBundle buildInitialTrainingSeedBundle() {
  const gymId = 'sport_gym';
  const calisthenicsId = 'sport_calisthenics';
  const karateId = 'sport_karate';
  const hybridId = 'sport_hybrid';
  const judoId = 'sport_judo';
  const runningId = 'sport_running';
  const officeId = 'sport_office';

  const gymHypertrophyTypeId = 'type_gym_hypertrophy';
  const gymStrengthTypeId = 'type_gym_strength';
  const gymPowerbuildingTypeId = 'type_gym_powerbuilding';
  const calisthenicsPushTypeId = 'type_calisthenics_push';
  const calisthenicsPullTypeId = 'type_calisthenics_pull';
  const calisthenicsLegsTypeId = 'type_calisthenics_legs';
  const karateTypeId = 'type_karate_kihon';
  const karateKataTypeId = 'type_karate_kata';
  const hybridConditioningTypeId = 'type_hybrid_conditioning';
  const judoStandingTypeId = 'type_judo_standing';
  const judoGroundTypeId = 'type_judo_ground';
  const runningTypeId = 'type_running_base';
  const officeTypeId = 'type_office_mobility';

  const legsId = 'muscle_legs';
  const chestId = 'muscle_chest';
  const backId = 'muscle_back';
  const shouldersId = 'muscle_shoulders';
  const coreId = 'muscle_core';
  const mixedId = 'muscle_mixed';

  final sports = [
    const SportModel(id: 'sport_boxing', name: 'Boxeo'),
    const SportModel(
      id: gymId,
      name: 'Gimnasio',
      iconName: 'fitness_center',
      description: 'Fuerza, hipertrofia y transferencia atlética.',
    ),
    const SportModel(
      id: calisthenicsId,
      name: 'Calistenia',
      iconName: 'accessibility_new',
      description:
          'Fuerza relativa, control corporal, habilidades y progresiones con peso corporal.',
    ),
    const SportModel(
      id: karateId,
      name: 'Karate',
      iconName: 'sports_martial_arts',
      description: 'Técnica, velocidad y coordinación.',
    ),
    const SportModel(
      id: hybridId,
      name: 'Híbrido',
      iconName: 'bolt',
      description: 'Fuerza, acondicionamiento y transferencia deportiva.',
    ),
    const SportModel(
      id: judoId,
      name: 'Judo',
      iconName: 'sports_martial_arts',
      description: 'Agarres, proyecciones, control y lucha en suelo.',
    ),
    const SportModel(
      id: runningId,
      name: 'Running',
      iconName: 'directions_run',
      description: 'Base aeróbica y resistencia.',
    ),
    const SportModel(
      id: officeId,
      name: 'Movilidad',
      iconName: 'self_improvement',
      description: 'Descompresión, postura y recuperación activa.',
    ),
  ];

  final trainingTypes = [
    const TrainingTypeModel(
      id: 'type_box_conditioning',
      sportId: 'sport_boxing',
      name: 'Acondicionamiento de boxeo',
    ),
    const TrainingTypeModel(
      id: gymHypertrophyTypeId,
      sportId: gymId,
      name: 'Hipertrofia funcional',
      description: 'Volumen útil con foco en fuerza visible.',
    ),
    const TrainingTypeModel(
      id: gymStrengthTypeId,
      sportId: gymId,
      name: 'Fuerza base',
      description: 'Patrones básicos pesados y progresión lineal.',
    ),
    const TrainingTypeModel(
      id: gymPowerbuildingTypeId,
      sportId: gymId,
      name: 'Powerbuilding',
      description: 'Base fuerte con accesorios de hipertrofia.',
    ),
    const TrainingTypeModel(
      id: calisthenicsPushTypeId,
      sportId: calisthenicsId,
      name: 'Calistenia Push',
      description: 'Empuje corporal: fondos, flexiones, pica y pino.',
    ),
    const TrainingTypeModel(
      id: calisthenicsPullTypeId,
      sportId: calisthenicsId,
      name: 'Calistenia Pull',
      description: 'Tirón corporal: dominadas, remos invertidos y agarre.',
    ),
    const TrainingTypeModel(
      id: calisthenicsLegsTypeId,
      sportId: calisthenicsId,
      name: 'Calistenia Legs y Core',
      description: 'Piernas unilaterales, potencia y core en barra.',
    ),
    const TrainingTypeModel(
      id: karateTypeId,
      sportId: karateId,
      name: 'Kihon y Kumite',
      description: 'Potencia técnica y desplazamientos.',
    ),
    const TrainingTypeModel(
      id: karateKataTypeId,
      sportId: karateId,
      name: 'Kata y precisión',
      description: 'Control técnico, secuencia y timing.',
    ),
    const TrainingTypeModel(
      id: hybridConditioningTypeId,
      sportId: hybridId,
      name: 'Acondicionamiento híbrido',
      description: 'Bloques mixtos de potencia, cardio y fuerza.',
    ),
    const TrainingTypeModel(
      id: judoStandingTypeId,
      sportId: judoId,
      name: 'Tachi-waza',
      description: 'Entradas, kuzushi y proyecciones de pie.',
    ),
    const TrainingTypeModel(
      id: judoGroundTypeId,
      sportId: judoId,
      name: 'Ne-waza',
      description: 'Control, transición y finalización en suelo.',
    ),
    const TrainingTypeModel(
      id: runningTypeId,
      sportId: runningId,
      name: 'Base aeróbica',
      description: 'Rodajes, técnica y bloques progresivos.',
    ),
    const TrainingTypeModel(
      id: officeTypeId,
      sportId: officeId,
      name: 'Movilidad y postura',
      description: 'Recuperación activa para trabajo de escritorio.',
    ),
  ];

  final muscleGroups = [
    const MuscleGroupModel(id: legsId, name: 'Piernas'),
    const MuscleGroupModel(id: chestId, name: 'Pectorales'),
    const MuscleGroupModel(id: backId, name: 'Espalda'),
    const MuscleGroupModel(id: shouldersId, name: 'Hombros'),
    const MuscleGroupModel(id: coreId, name: 'Core'),
    const MuscleGroupModel(id: mixedId, name: 'Varios'),
  ];

  ExerciseModel createExercise({
    required String id,
    required String sportId,
    required String name,
    required List<String> primaryMuscles,
    List<String> trainingTypes = const [],
    String? description,
  }) {
    return ExerciseModel(
      id: id,
      sportId: sportId,
      name: name,
      description: description,
      primaryMuscles: primaryMuscles,
      trainingTypes: trainingTypes,
    );
  }

  final exercises = [
    const ExerciseModel(
      id: 'ex_box_rope',
      name: 'Salto de cuerda',
      sportId: 'sport_boxing',
      trainingTypes: ['type_box_conditioning'],
    ),
    const ExerciseModel(
      id: 'ex_box_steps',
      name: 'Desplazamientos de boxeo',
      sportId: 'sport_boxing',
      trainingTypes: ['type_box_conditioning'],
    ),
    createExercise(
      id: 'ex_back_squat',
      sportId: gymId,
      name: 'Sentadilla trasera',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [gymStrengthTypeId],
    ),
    createExercise(
      id: 'ex_hip_thrust',
      sportId: gymId,
      name: 'Hip Thrust',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_incline_press',
      sportId: gymId,
      name: 'Press inclinado',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_pull_up',
      sportId: gymId,
      name: 'Dominadas',
      primaryMuscles: const [backId],
      trainingTypes: const [gymStrengthTypeId],
    ),
    createExercise(
      id: 'ex_bench_press',
      sportId: gymId,
      name: 'Press banca',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [gymStrengthTypeId, gymPowerbuildingTypeId],
    ),
    createExercise(
      id: 'ex_deadlift',
      sportId: gymId,
      name: 'Peso muerto convencional',
      primaryMuscles: const [backId, legsId, coreId],
      trainingTypes: const [gymStrengthTypeId, gymPowerbuildingTypeId],
    ),
    createExercise(
      id: 'ex_rdl',
      sportId: gymId,
      name: 'Peso muerto rumano',
      primaryMuscles: const [legsId, backId],
      trainingTypes: const [gymHypertrophyTypeId, gymPowerbuildingTypeId],
    ),
    createExercise(
      id: 'ex_barbell_row',
      sportId: gymId,
      name: 'Remo con barra',
      primaryMuscles: const [backId, coreId],
      trainingTypes: const [gymStrengthTypeId, gymPowerbuildingTypeId],
    ),
    createExercise(
      id: 'ex_lat_pulldown',
      sportId: gymId,
      name: 'Jalón al pecho',
      primaryMuscles: const [backId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_overhead_press',
      sportId: gymId,
      name: 'Press militar',
      primaryMuscles: const [shouldersId, coreId],
      trainingTypes: const [gymStrengthTypeId, gymPowerbuildingTypeId],
    ),
    createExercise(
      id: 'ex_lateral_raise',
      sportId: gymId,
      name: 'Elevaciones laterales',
      primaryMuscles: const [shouldersId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_face_pull',
      sportId: gymId,
      name: 'Face Pull',
      primaryMuscles: const [shouldersId, backId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_leg_press',
      sportId: gymId,
      name: 'Prensa de piernas',
      primaryMuscles: const [legsId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_bulgarian_split_squat',
      sportId: gymId,
      name: 'Sentadilla búlgara',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_leg_curl',
      sportId: gymId,
      name: 'Curl femoral',
      primaryMuscles: const [legsId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_leg_extension',
      sportId: gymId,
      name: 'Extensión de cuádriceps',
      primaryMuscles: const [legsId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_seated_row',
      sportId: gymId,
      name: 'Remo sentado',
      primaryMuscles: const [backId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_dips',
      sportId: gymId,
      name: 'Fondos en paralelas',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [gymPowerbuildingTypeId],
    ),
    createExercise(
      id: 'ex_cable_fly',
      sportId: gymId,
      name: 'Aperturas en polea',
      primaryMuscles: const [chestId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_biceps_curl',
      sportId: gymId,
      name: 'Curl de bíceps',
      primaryMuscles: const [backId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_triceps_pushdown',
      sportId: gymId,
      name: 'Extensión de tríceps en polea',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [gymHypertrophyTypeId],
    ),
    createExercise(
      id: 'ex_kihon',
      sportId: karateId,
      name: 'Kihon de potencia',
      primaryMuscles: const [mixedId],
      trainingTypes: const [karateTypeId],
    ),
    createExercise(
      id: 'ex_kumite',
      sportId: karateId,
      name: 'Kumite técnico',
      primaryMuscles: const [mixedId],
      trainingTypes: const [karateTypeId],
    ),
    createExercise(
      id: 'ex_footwork',
      sportId: karateId,
      name: 'Desplazamientos rápidos',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [karateTypeId],
    ),
    createExercise(
      id: 'ex_karate_kata',
      sportId: karateId,
      name: 'Kata competitivo',
      primaryMuscles: const [mixedId, coreId],
      trainingTypes: const [karateKataTypeId],
    ),
    createExercise(
      id: 'ex_mae_geri',
      sportId: karateId,
      name: 'Mae Geri por series',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [karateTypeId],
    ),
    createExercise(
      id: 'ex_mawashi_geri',
      sportId: karateId,
      name: 'Mawashi Geri técnico',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [karateTypeId],
    ),
    createExercise(
      id: 'ex_gyaku_zuki_band',
      sportId: karateId,
      name: 'Gyaku Zuki con banda',
      primaryMuscles: const [shouldersId, coreId],
      trainingTypes: const [karateTypeId],
    ),
    createExercise(
      id: 'ex_mitt_rounds',
      sportId: karateId,
      name: 'Rounds al pao',
      primaryMuscles: const [mixedId],
      trainingTypes: const [karateTypeId],
    ),
    createExercise(
      id: 'ex_stance_switch',
      sportId: karateId,
      name: 'Cambios de guardia explosivos',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [karateKataTypeId, karateTypeId],
    ),
    createExercise(
      id: 'ex_sled_push',
      sportId: hybridId,
      name: 'Empuje de trineo',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [hybridConditioningTypeId],
    ),
    createExercise(
      id: 'ex_kb_swing',
      sportId: hybridId,
      name: 'Kettlebell Swing',
      primaryMuscles: const [legsId, backId, coreId],
      trainingTypes: const [hybridConditioningTypeId],
    ),
    createExercise(
      id: 'ex_row_erg',
      sportId: hybridId,
      name: 'Intervalos en remo',
      primaryMuscles: const [legsId, backId, coreId],
      trainingTypes: const [hybridConditioningTypeId],
    ),
    createExercise(
      id: 'ex_burpee_broad_jump',
      sportId: hybridId,
      name: 'Burpee Broad Jump',
      primaryMuscles: const [mixedId],
      trainingTypes: const [hybridConditioningTypeId],
    ),
    createExercise(
      id: 'ex_farmers_walk',
      sportId: hybridId,
      name: 'Farmer Carry',
      primaryMuscles: const [backId, shouldersId, coreId],
      trainingTypes: const [hybridConditioningTypeId],
    ),
    createExercise(
      id: 'ex_sandbag_clean',
      sportId: hybridId,
      name: 'Sandbag Clean',
      primaryMuscles: const [legsId, backId, coreId],
      trainingTypes: const [hybridConditioningTypeId],
    ),
    createExercise(
      id: 'ex_uchikomi',
      sportId: judoId,
      name: 'Uchikomi',
      primaryMuscles: const [mixedId, coreId],
      trainingTypes: const [judoStandingTypeId],
    ),
    createExercise(
      id: 'ex_nagekomi',
      sportId: judoId,
      name: 'Nagekomi',
      primaryMuscles: const [mixedId, legsId, coreId],
      trainingTypes: const [judoStandingTypeId],
    ),
    createExercise(
      id: 'ex_grip_fight',
      sportId: judoId,
      name: 'Grip Fighting',
      primaryMuscles: const [backId, shouldersId, coreId],
      trainingTypes: const [judoStandingTypeId],
    ),
    createExercise(
      id: 'ex_osoto_gari',
      sportId: judoId,
      name: 'Osoto Gari por repeticiones',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [judoStandingTypeId],
    ),
    createExercise(
      id: 'ex_randori_tachi',
      sportId: judoId,
      name: 'Randori Tachi-waza',
      primaryMuscles: const [mixedId],
      trainingTypes: const [judoStandingTypeId],
    ),
    createExercise(
      id: 'ex_newaza_transition',
      sportId: judoId,
      name: 'Transiciones de Ne-waza',
      primaryMuscles: const [coreId, mixedId],
      trainingTypes: const [judoGroundTypeId],
    ),
    createExercise(
      id: 'ex_bridge_shrimp',
      sportId: judoId,
      name: 'Puente y shrimp',
      primaryMuscles: const [coreId, backId],
      trainingTypes: const [judoGroundTypeId],
    ),
    createExercise(
      id: 'ex_juji_gatame',
      sportId: judoId,
      name: 'Drill de Juji Gatame',
      primaryMuscles: const [coreId, mixedId],
      trainingTypes: const [judoGroundTypeId],
    ),
    createExercise(
      id: 'ex_easy_run',
      sportId: runningId,
      name: 'Rodaje Z2',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [runningTypeId],
    ),
    createExercise(
      id: 'ex_running_drills',
      sportId: runningId,
      name: 'Técnica de carrera',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [runningTypeId],
    ),
    createExercise(
      id: 'ex_stride',
      sportId: runningId,
      name: 'Strides controlados',
      primaryMuscles: const [legsId],
      trainingTypes: const [runningTypeId],
    ),
    createExercise(
      id: 'ex_dead_hang',
      sportId: officeId,
      name: 'Dead Hang',
      primaryMuscles: const [backId],
      trainingTypes: const [officeTypeId],
    ),
    createExercise(
      id: 'ex_wall_slide',
      sportId: officeId,
      name: 'Wall Slides',
      primaryMuscles: const [backId, shouldersId],
      trainingTypes: const [officeTypeId],
    ),
    createExercise(
      id: 'ex_hip_mobility',
      sportId: officeId,
      name: 'Movilidad de cadera',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [officeTypeId],
    ),
    createExercise(
      id: 'ex_cal_hspu_wall',
      sportId: calisthenicsId,
      name: 'Flexiones en pino apoyado en la pared',
      primaryMuscles: const [shouldersId, chestId, coreId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_press',
      sportId: calisthenicsId,
      name: 'Empuje con banda de resistencia',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_pushup',
      sportId: calisthenicsId,
      name: 'Flexiones normales',
      primaryMuscles: const [chestId, coreId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_archer_pushup',
      sportId: calisthenicsId,
      name: 'Flexiones arqueras',
      primaryMuscles: const [chestId, shouldersId, coreId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_decline_pushup',
      sportId: calisthenicsId,
      name: 'Flexiones declinadas',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_dips',
      sportId: calisthenicsId,
      name: 'Fondos en paralelas',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_assisted_dips',
      sportId: calisthenicsId,
      name: 'Fondos con liga asistida',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_pike_pushup',
      sportId: calisthenicsId,
      name: 'Flexiones en pica (Pike Push-up)',
      primaryMuscles: const [shouldersId, chestId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_lateral_raise',
      sportId: calisthenicsId,
      name: 'Elevaciones laterales (mochila / banda)',
      primaryMuscles: const [shouldersId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_diamond_pushup',
      sportId: calisthenicsId,
      name: 'Flexiones diamante',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_pseudo_planche',
      sportId: calisthenicsId,
      name: 'Flexiones con inclinación hacia adelante (Pseudo planche suave)',
      primaryMuscles: const [shouldersId, chestId, coreId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_triceps',
      sportId: calisthenicsId,
      name: 'Extensiones de tríceps corporales (barra / banda)',
      primaryMuscles: const [chestId, shouldersId],
      trainingTypes: const [calisthenicsPushTypeId],
    ),
    createExercise(
      id: 'ex_cal_pullup',
      sportId: calisthenicsId,
      name: 'Dominadas pronas',
      primaryMuscles: const [backId, coreId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_wide_pullup',
      sportId: calisthenicsId,
      name: 'Dominadas agarre amplio',
      primaryMuscles: const [backId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_lat_pull',
      sportId: calisthenicsId,
      name: 'Jalón / pull-apart con banda de resistencia',
      primaryMuscles: const [backId, shouldersId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_chinup',
      sportId: calisthenicsId,
      name: 'Dominadas supinas (Chin-ups)',
      primaryMuscles: const [backId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_assisted_pullup',
      sportId: calisthenicsId,
      name: 'Dominadas con liga asistida',
      primaryMuscles: const [backId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_australian_row',
      sportId: calisthenicsId,
      name: 'Remo australiano',
      primaryMuscles: const [backId, shouldersId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_elevated_row',
      sportId: calisthenicsId,
      name: 'Remo unilateral con mochila',
      primaryMuscles: const [backId, coreId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_archer_pullup',
      sportId: calisthenicsId,
      name: 'Dominadas con agarre neutro',
      primaryMuscles: const [backId, coreId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_face_pull',
      sportId: calisthenicsId,
      name: 'Face pull (anillas / banda)',
      primaryMuscles: const [shouldersId, backId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_bicep_curl',
      sportId: calisthenicsId,
      name: 'Curl de bíceps (mochila / banda / anillas)',
      primaryMuscles: const [backId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_scapular_pullup',
      sportId: calisthenicsId,
      name: 'Retracciones escapulares en barra',
      primaryMuscles: const [backId, shouldersId],
      trainingTypes: const [calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_pistol_squat',
      sportId: calisthenicsId,
      name: 'Sentadilla a una pierna asistida (progresión pistol)',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_squat',
      sportId: calisthenicsId,
      name: 'Sentadilla con banda de resistencia',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_air_squat',
      sportId: calisthenicsId,
      name: 'Sentadillas libres',
      primaryMuscles: const [legsId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_bulgarian_bw',
      sportId: calisthenicsId,
      name: 'Sentadilla búlgara corporal',
      primaryMuscles: const [legsId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_nordic_curl',
      sportId: calisthenicsId,
      name: 'Curl femoral deslizante / nórdico asistido',
      primaryMuscles: const [legsId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_band_rdl',
      sportId: calisthenicsId,
      name: 'Peso muerto rumano a una pierna (corporal / mochila)',
      primaryMuscles: const [legsId, backId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_jump_squat',
      sportId: calisthenicsId,
      name: 'Sentadilla con salto',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_walking_lunge_bw',
      sportId: calisthenicsId,
      name: 'Zancadas caminando',
      primaryMuscles: const [legsId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_single_glute_bridge',
      sportId: calisthenicsId,
      name: 'Puente de glúteo a una pierna',
      primaryMuscles: const [legsId, coreId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_sissy_squat',
      sportId: calisthenicsId,
      name: 'Sissy squat asistido / sentadilla talones elevados',
      primaryMuscles: const [legsId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_calf_raise_single',
      sportId: calisthenicsId,
      name: 'Elevación de talón a una pierna',
      primaryMuscles: const [legsId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
    createExercise(
      id: 'ex_cal_hanging_leg_raise',
      sportId: calisthenicsId,
      name: 'Elevación de rodillas colgado (progresión piernas)',
      primaryMuscles: const [coreId],
      trainingTypes: const [calisthenicsLegsTypeId, calisthenicsPullTypeId],
    ),
    createExercise(
      id: 'ex_cal_l_sit_plank',
      sportId: calisthenicsId,
      name: 'Plancha abdominal / Tuck L-Sit',
      primaryMuscles: const [coreId],
      trainingTypes: const [calisthenicsLegsTypeId],
    ),
  ];

  List<SetConfigModel> repSets(int count, int minReps, [int? maxReps, int? rir]) {
    return List.generate(
      count,
      (i) => SetConfigModel(
        setOrder: i + 1,
        targetRepsMin: minReps,
        targetRepsMax: maxReps ?? minReps,
        targetRir: rir,
      ),
    );
  }

  final templates = [
    WorkoutTemplateModel(
      id: 'tpl_calisthenics_ppl_sunday',
      name: 'Calistenia Ultimate PPL 6× (desde Domingo)',
      description:
          'PPL 6 días/semana de calistenia + bandas iniciando en Domingo (13 semanas · 3 fases + deload): Dom Push 1, Lun Pull 1, Mar Legs 1, Mié Push 2, Jue Pull 2, Vie Legs 2, Sáb Descanso.',
      sportId: calisthenicsId,
      days: [
        WorkoutDayModel(
          id: 'day_cal_ppl_dom_push1',
          name: 'Domingo: Push #1',
          weekday: 7,
          trainingTypeIds: const [calisthenicsPushTypeId],
          exercises: [
            ExerciseConfigModel(
              exerciseId: 'ex_cal_hspu_wall',
              orderIndex: 0,
              prescription: '3 × 7–10 · RPE 8–9',
              sets: repSets(3, 7, 10, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_band_lateral_raise',
              orderIndex: 1,
              prescription: '3 × 10–12 · RPE 8–9 (mochila o banda)',
              sets: repSets(3, 10, 12, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_pushup',
              orderIndex: 2,
              prescription: '2 × 25 · RPE 9',
              sets: repSets(2, 25, 25, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_archer_pushup',
              orderIndex: 3,
              prescription: '3 × 6–8 · RPE 9',
              sets: repSets(3, 6, 8, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_decline_pushup',
              orderIndex: 4,
              prescription: '3 × 10–15 · RPE 9',
              sets: repSets(3, 10, 15, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_dips',
              orderIndex: 5,
              prescription: '3 × 12–15 · RPE 9–10 (+ drop con liga)',
              sets: repSets(3, 12, 15, 1),
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_cal_ppl_lun_pull1',
          name: 'Lunes: Pull #1',
          weekday: 1,
          trainingTypeIds: const [calisthenicsPullTypeId],
          exercises: [
            ExerciseConfigModel(
              exerciseId: 'ex_cal_pullup',
              orderIndex: 0,
              prescription: '3 × 5–8 · RPE 8–9 (+ drop con liga)',
              sets: repSets(3, 5, 8, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_scapular_pullup',
              orderIndex: 1,
              prescription: '3 × 10–12 · RPE 8 (control escapular)',
              sets: repSets(3, 10, 12, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_australian_row',
              orderIndex: 2,
              prescription: '3 × 12–15 · RPE 8–9',
              sets: repSets(3, 12, 15, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_archer_pullup',
              orderIndex: 3,
              prescription: '3 × 5–8 · RPE 8–9 (+ drop con liga)',
              sets: repSets(3, 5, 8, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_elevated_row',
              orderIndex: 4,
              prescription: '3 × 10–12 c/l · RPE 9 (mochila)',
              sets: repSets(3, 10, 12, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_chinup',
              orderIndex: 5,
              prescription: '3 × 6–10 · RPE 9 (+ drop con liga)',
              sets: repSets(3, 6, 10, 1),
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_cal_ppl_mar_legs1',
          name: 'Martes: Legs #1',
          weekday: 2,
          trainingTypeIds: const [calisthenicsLegsTypeId],
          exercises: [
            ExerciseConfigModel(
              exerciseId: 'ex_cal_pistol_squat',
              orderIndex: 0,
              prescription: '3 × 6–8 c/l · RPE 8 (asistida en silla/barra)',
              sets: repSets(3, 6, 8, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_bulgarian_bw',
              orderIndex: 1,
              prescription: '3 × 10–12 c/l · RPE 8–9 (corporal o mochila)',
              sets: repSets(3, 10, 12, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_air_squat',
              orderIndex: 2,
              prescription: '2 × 20–25 · RPE 8–9 (profundas y controladas)',
              sets: repSets(2, 20, 25, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_nordic_curl',
              orderIndex: 3,
              prescription: '3 × 8–12 · RPE 8–9 (deslizante en suelo)',
              sets: repSets(3, 8, 12, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_calf_raise_single',
              orderIndex: 4,
              prescription: '3 × 15–20 · RPE 9',
              sets: repSets(3, 15, 20, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_hanging_leg_raise',
              orderIndex: 5,
              prescription: '3 × 10–12 · RPE 8–9 (rodillas al pecho)',
              sets: repSets(3, 10, 12, 2),
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_cal_ppl_mie_push2',
          name: 'Miércoles: Push #2',
          weekday: 3,
          trainingTypeIds: const [calisthenicsPushTypeId],
          exercises: [
            ExerciseConfigModel(
              exerciseId: 'ex_cal_pike_pushup',
              orderIndex: 0,
              prescription: '3 × 8–10 · RPE 8–9',
              sets: repSets(3, 8, 10, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_band_lateral_raise',
              orderIndex: 1,
              prescription: '3 × 12–15 · RPE 8–9 (mochila o banda)',
              sets: repSets(3, 12, 15, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_pseudo_planche',
              orderIndex: 2,
              prescription: '3 × 8–12 · RPE 8–9 (inclinación cómoda)',
              sets: repSets(3, 8, 12, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_diamond_pushup',
              orderIndex: 3,
              prescription: '3 × 10–15 · RPE 9',
              sets: repSets(3, 10, 15, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_band_triceps',
              orderIndex: 4,
              prescription: '3 × 10–15 · RPE 9 (barra alta o banda)',
              sets: repSets(3, 10, 15, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_dips',
              orderIndex: 5,
              prescription: '3 × 10–15 · RPE 9 (+ drop con liga)',
              sets: repSets(3, 10, 15, 1),
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_cal_ppl_jue_pull2',
          name: 'Jueves: Pull #2',
          weekday: 4,
          trainingTypeIds: const [calisthenicsPullTypeId],
          exercises: [
            ExerciseConfigModel(
              exerciseId: 'ex_cal_wide_pullup',
              orderIndex: 0,
              prescription: '3 × 4–8 · RPE 8–9 (+ drop con liga)',
              sets: repSets(3, 4, 8, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_band_face_pull',
              orderIndex: 1,
              prescription: '3 × 12–15 · RPE 8–9 (anillas o banda)',
              sets: repSets(3, 12, 15, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_australian_row',
              orderIndex: 2,
              prescription: '3 × 12–15 · RPE 9',
              sets: repSets(3, 12, 15, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_chinup',
              orderIndex: 3,
              prescription: '3 × 6–10 · RPE 9 (+ drop con liga)',
              sets: repSets(3, 6, 10, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_band_bicep_curl',
              orderIndex: 4,
              prescription: '3 × 12–15 · RPE 9 (mochila o banda)',
              sets: repSets(3, 12, 15, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_hanging_leg_raise',
              orderIndex: 5,
              prescription: '3 × 10–12 · RPE 8–9 (rodillas al pecho)',
              sets: repSets(3, 10, 12, 2),
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_cal_ppl_vie_legs2',
          name: 'Viernes: Legs #2',
          weekday: 5,
          trainingTypeIds: const [calisthenicsLegsTypeId],
          exercises: [
            ExerciseConfigModel(
              exerciseId: 'ex_cal_jump_squat',
              orderIndex: 0,
              prescription: '3 × 8–10 · RPE 8',
              sets: repSets(3, 8, 10, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_walking_lunge_bw',
              orderIndex: 1,
              prescription: '2 × 16–20 pasos · RPE 8–9 (corporal o mochila)',
              sets: repSets(2, 16, 20, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_band_rdl',
              orderIndex: 2,
              prescription: '3 × 10–12 c/l · RPE 8–9 (corporal o mochila)',
              sets: repSets(3, 10, 12, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_single_glute_bridge',
              orderIndex: 3,
              prescription: '3 × 12–15 c/l · RPE 8–9',
              sets: repSets(3, 12, 15, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_sissy_squat',
              orderIndex: 4,
              prescription: '3 × 10–12 · RPE 8–9 (talones elevados o asistido)',
              sets: repSets(3, 10, 12, 2),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_calf_raise_single',
              orderIndex: 5,
              prescription: '3 × 15–20 · RPE 9',
              sets: repSets(3, 15, 20, 1),
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_cal_l_sit_plank',
              orderIndex: 6,
              prescription: '3 × 30–40 s · RPE 8–9 (plancha o tuck)',
              sets: const [
                SetConfigModel(setOrder: 1, durationSeconds: 30, targetRir: 2),
                SetConfigModel(setOrder: 2, durationSeconds: 35, targetRir: 2),
                SetConfigModel(setOrder: 3, durationSeconds: 40, targetRir: 1),
              ],
            ),
          ],
        ),
        const WorkoutDayModel(
          id: 'day_cal_ppl_sab_rest',
          name: 'Sábado: Descanso',
          weekday: 6,
          isRestDay: true,
        ),
      ],
    ),
    const WorkoutTemplateModel(
      id: 'tpl_box_conditioning',
      name: 'Boxeo · acondicionamiento',
      sportId: 'sport_boxing',
      days: [
        WorkoutDayModel(
          id: 'box_conditioning',
          name: 'Lunes',
          trainingTypeIds: ['type_box_conditioning'],
          exercises: [
            ExerciseConfigModel(exerciseId: 'ex_box_rope'),
            ExerciseConfigModel(exerciseId: 'ex_box_steps'),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_gym_upper_lower_ppl',
      name: 'Upper Lower PPL',
      description:
          'División de 5 días: Lunes Upper, Martes Lower, Miércoles descanso, Jueves Push, Viernes Pull, Sábado Legs.',
      sportId: gymId,
      days: [
        WorkoutDayModel(
          id: 'day_ulppl_upper',
          name: 'Lunes: Upper',
          trainingTypeIds: const [gymPowerbuildingTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_incline_press',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 8),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_pull_up',
              orderIndex: 1,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 8),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_lateral_raise',
              orderIndex: 2,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_ulppl_lower',
          name: 'Martes: Lower',
          trainingTypeIds: const [gymStrengthTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_back_squat',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 5, targetRepsMax: 6),
                SetConfigModel(setOrder: 2, targetRepsMin: 5, targetRepsMax: 6),
                SetConfigModel(setOrder: 3, targetRepsMin: 5, targetRepsMax: 6),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_hip_thrust',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 8,
                  targetRepsMax: 10,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 8,
                  targetRepsMax: 10,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_leg_curl',
              orderIndex: 2,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_ulppl_rest_mid',
          name: 'Miércoles: Descanso',
          isRestDay: true,
        ),
        WorkoutDayModel(
          id: 'day_ulppl_push',
          name: 'Jueves: Push',
          trainingTypeIds: const [gymHypertrophyTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_bench_press',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 8),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_overhead_press',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 8,
                  targetRepsMax: 10,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 8,
                  targetRepsMax: 10,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_lateral_raise',
              orderIndex: 2,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_ulppl_pull',
          name: 'Viernes: Pull',
          trainingTypeIds: const [gymHypertrophyTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_barbell_row',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 8),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_lat_pulldown',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_biceps_curl',
              orderIndex: 2,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_ulppl_legs',
          name: 'Sábado: Legs',
          trainingTypeIds: const [gymHypertrophyTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_leg_press',
              orderIndex: 0,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 3,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_leg_curl',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_ulppl_rest_sun',
          name: 'Domingo: Descanso',
          isRestDay: true,
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_gym_push_pull_legs',
      name: 'Push Pull Legs',
      description:
          'División clásica de gimnasio con foco en fuerza e hipertrofia.',
      sportId: gymId,
      days: [
        WorkoutDayModel(
          id: 'day_ppl_push',
          name: 'Push',
          trainingTypeIds: const [gymPowerbuildingTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_bench_press',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 5, targetRepsMax: 6),
                SetConfigModel(setOrder: 2, targetRepsMin: 5, targetRepsMax: 6),
                SetConfigModel(setOrder: 3, targetRepsMin: 5, targetRepsMax: 6),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_overhead_press',
              orderIndex: 1,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 8),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_lateral_raise',
              orderIndex: 2,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_ppl_pull',
          name: 'Pull',
          trainingTypeIds: const [gymPowerbuildingTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_barbell_row',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 8),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_lat_pulldown',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_biceps_curl',
              orderIndex: 2,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_ppl_legs',
          name: 'Legs',
          trainingTypeIds: const [gymHypertrophyTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_back_squat',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 5, targetRepsMax: 6),
                SetConfigModel(setOrder: 2, targetRepsMin: 5, targetRepsMax: 6),
                SetConfigModel(setOrder: 3, targetRepsMin: 5, targetRepsMax: 6),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_leg_press',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_leg_curl',
              orderIndex: 2,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_hybrid_vbt_karate',
      name: 'Plan Híbrido: VBT + Karate',
      description:
          'Bloque mixto de fuerza, karate y movilidad para transferencia atlética.',
      sportId: gymId,
      days: [
        WorkoutDayModel(
          id: 'day_hybrid_lower',
          name: 'Lunes: Fuerza de piernas',
          trainingTypeIds: const [gymStrengthTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_back_squat',
              orderIndex: 0,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 5,
                  targetRepsMax: 5,
                  restSeconds: 180,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 5,
                  targetRepsMax: 5,
                  restSeconds: 180,
                ),
                SetConfigModel(
                  setOrder: 3,
                  targetRepsMin: 5,
                  targetRepsMax: 5,
                  restSeconds: 180,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_hip_thrust',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 8,
                  targetRepsMax: 8,
                  targetRir: 2,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 8,
                  targetRepsMax: 8,
                  targetRir: 2,
                ),
                SetConfigModel(
                  setOrder: 3,
                  targetRepsMin: 8,
                  targetRepsMax: 8,
                  targetRir: 2,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_hybrid_karate',
          name: 'Miércoles: Karate técnico',
          trainingTypeIds: const [karateTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_kihon',
              orderIndex: 0,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 1200)],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_kumite',
              orderIndex: 1,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 1500)],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_hybrid_mobility',
          name: 'Viernes: Movilidad invisible',
          trainingTypeIds: const [officeTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_dead_hang',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, durationSeconds: 45),
                SetConfigModel(setOrder: 2, durationSeconds: 45),
                SetConfigModel(setOrder: 3, durationSeconds: 45),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_wall_slide',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 15,
                  targetRepsMax: 15,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 15,
                  targetRepsMax: 15,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_hybrid_engine',
      name: 'Hybrid Engine',
      description:
          'Sesiones mixtas para mejorar potencia, grip y tolerancia al esfuerzo.',
      sportId: hybridId,
      days: [
        WorkoutDayModel(
          id: 'day_hybrid_power',
          name: 'Potencia y carga',
          trainingTypeIds: const [hybridConditioningTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_sandbag_clean',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 6),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 6),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 6),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_farmers_walk',
              orderIndex: 1,
              sets: [
                SetConfigModel(setOrder: 1, durationSeconds: 60),
                SetConfigModel(setOrder: 2, durationSeconds: 60),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_hybrid_conditioning',
          name: 'Condicionamiento',
          trainingTypeIds: const [hybridConditioningTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_row_erg',
              orderIndex: 0,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 900)],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_burpee_broad_jump',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 10,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 10,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_gym_upper_lower',
      name: 'Torso/Pierna Base',
      description: 'Plantilla simple para fuerza e hipertrofia en gimnasio.',
      sportId: gymId,
      days: [
        WorkoutDayModel(
          id: 'day_upper',
          name: 'Torso',
          trainingTypeIds: const [gymHypertrophyTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_incline_press',
              orderIndex: 0,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 8,
                  targetRepsMax: 10,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 8,
                  targetRepsMax: 10,
                ),
                SetConfigModel(
                  setOrder: 3,
                  targetRepsMin: 8,
                  targetRepsMax: 10,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_pull_up',
              orderIndex: 1,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 2, targetRepsMin: 6, targetRepsMax: 8),
                SetConfigModel(setOrder: 3, targetRepsMin: 6, targetRepsMax: 8),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_lower',
          name: 'Pierna',
          trainingTypeIds: const [gymStrengthTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_back_squat',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 5, targetRepsMax: 5),
                SetConfigModel(setOrder: 2, targetRepsMin: 5, targetRepsMax: 5),
                SetConfigModel(setOrder: 3, targetRepsMin: 5, targetRepsMax: 5),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_hip_thrust',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 10,
                  targetRepsMax: 12,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_running_5k',
      name: 'Base 5K + técnica',
      description:
          'Plantilla inicial para construir base aeróbica y eficiencia.',
      sportId: runningId,
      days: [
        WorkoutDayModel(
          id: 'day_running_base',
          name: 'Rodaje principal',
          trainingTypeIds: const [runningTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_easy_run',
              orderIndex: 0,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 2400)],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_stride',
              orderIndex: 1,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 6, targetRepsMax: 6),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_running_technique',
          name: 'Técnica y movilidad',
          trainingTypeIds: const [runningTypeId, officeTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_running_drills',
              orderIndex: 0,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 900)],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_hip_mobility',
              orderIndex: 1,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 600)],
            ),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_judo_competition_base',
      name: 'Base Competitiva de Judo',
      description: 'Bloque base para entradas, randori y transición al suelo.',
      sportId: judoId,
      days: [
        WorkoutDayModel(
          id: 'day_judo_tachi',
          name: 'Tachi-waza',
          trainingTypeIds: const [judoStandingTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_uchikomi',
              orderIndex: 0,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 900)],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_nagekomi',
              orderIndex: 1,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 900)],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_grip_fight',
              orderIndex: 2,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 480)],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_judo_ground',
          name: 'Ne-waza',
          trainingTypeIds: const [judoGroundTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_newaza_transition',
              orderIndex: 0,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 900)],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_bridge_shrimp',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 12,
                  targetRepsMax: 12,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 12,
                  targetRepsMax: 12,
                ),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_juji_gatame',
              orderIndex: 2,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 600)],
            ),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_karate_kumite_base',
      name: 'Kumite Base Competitiva',
      description:
          'Sesiones técnicas y de desplazamiento para sostener velocidad, lectura y reacción.',
      sportId: karateId,
      days: [
        WorkoutDayModel(
          id: 'day_karate_power',
          name: 'Martes: Técnica explosiva',
          weekday: 2,
          trainingTypeIds: const [karateTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_kihon',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, durationSeconds: 900),
                SetConfigModel(setOrder: 2, durationSeconds: 900),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_footwork',
              orderIndex: 1,
              sets: [
                SetConfigModel(setOrder: 1, durationSeconds: 600),
                SetConfigModel(setOrder: 2, durationSeconds: 600),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_karate_kumite',
          name: 'Jueves: Kumite técnico',
          weekday: 4,
          trainingTypeIds: const [karateTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_kumite',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, durationSeconds: 1200),
                SetConfigModel(setOrder: 2, durationSeconds: 1200),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_footwork',
              orderIndex: 1,
              sets: [
                SetConfigModel(setOrder: 1, targetRepsMin: 8, targetRepsMax: 8),
              ],
            ),
          ],
        ),
      ],
    ),
    WorkoutTemplateModel(
      id: 'tpl_mobility_reset',
      name: 'Reset de Movilidad',
      description:
          'Bloque corto para movilidad de hombro, columna y cadera en días de carga mental.',
      sportId: officeId,
      days: [
        WorkoutDayModel(
          id: 'day_mobility_upper',
          name: 'Lunes: Apertura superior',
          trainingTypeIds: const [officeTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_dead_hang',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, durationSeconds: 40),
                SetConfigModel(setOrder: 2, durationSeconds: 40),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_wall_slide',
              orderIndex: 1,
              sets: [
                SetConfigModel(
                  setOrder: 1,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
                SetConfigModel(
                  setOrder: 2,
                  targetRepsMin: 12,
                  targetRepsMax: 15,
                ),
              ],
            ),
          ],
        ),
        WorkoutDayModel(
          id: 'day_mobility_hips',
          name: 'Viernes: Cadera y descarga',
          trainingTypeIds: const [officeTypeId],
          exercises: const [
            ExerciseConfigModel(
              exerciseId: 'ex_hip_mobility',
              orderIndex: 0,
              sets: [
                SetConfigModel(setOrder: 1, durationSeconds: 600),
                SetConfigModel(setOrder: 2, durationSeconds: 600),
              ],
            ),
            ExerciseConfigModel(
              exerciseId: 'ex_dead_hang',
              orderIndex: 1,
              sets: [SetConfigModel(setOrder: 1, durationSeconds: 45)],
            ),
          ],
        ),
      ],
    ),
  ];

  const weekdayLabels = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  final weeklyTemplates = templates.map((template) {
    final sportsForTemplate = template.days
        .expand((day) => day.trainingTypeIds)
        .map((id) => trainingTypes.firstWhere((type) => type.id == id).sportId)
        .toSet()
        .toList();
    final hasExplicitWeekdays = template.days.any(
      (day) =>
          day.weekday != null ||
          weekdayLabels.any(
            (label) => day.name.toLowerCase().contains(label),
          ),
    );
    final days = List.generate(7, (index) {
      final label = weekdayLabels[index];
      final matching = template.days.where(
        (day) =>
            day.weekday == index + 1 || day.name.toLowerCase().contains(label),
      );
      final source = matching.isNotEmpty
          ? matching.first
          : (!hasExplicitWeekdays && index < template.days.length)
          ? template.days[index]
          : null;
      final defaultLabel = '${label[0].toUpperCase()}${label.substring(1)}';
      return WorkoutDayModel(
        id: source?.id ?? 'day_${template.id}_${index + 1}',
        name: source != null && source.name.trim().isNotEmpty
            ? source.name
            : defaultLabel,
        weekday: index + 1,
        isRestDay: source == null || source.isRestDay,
        trainingTypeIds: source?.trainingTypeIds ?? const [],
        exercises: source?.exercises ?? const [],
      );
    });
    return template.copyWith(
      sportIds: sportsForTemplate.isEmpty
          ? [template.sportId]
          : sportsForTemplate,
      days: days,
    );
  }).toList();

  return TrainingSeedBundle(
    sports: sports,
    trainingTypes: trainingTypes,
    muscleGroups: muscleGroups,
    exercises: exercises,
    templates: weeklyTemplates,
  );
}

Future<void> seedKarateGymHybridPlan(TrainingRepository repo) async {
  if (repo.getSports().isNotEmpty) return;

  final bundle = buildInitialTrainingSeedBundle();

  for (final s in bundle.sports) {
    await repo.saveSport(s);
  }
  for (final type in bundle.trainingTypes) {
    await repo.saveTrainingType(type);
  }
  for (final muscle in bundle.muscleGroups) {
    await repo.saveMuscleGroup(muscle);
  }
  for (final e in bundle.exercises) {
    await repo.saveExercise(e);
  }
  for (final template in bundle.templates) {
    await repo.saveTemplate(template);
  }
}

import '../models/workout_routine_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/gemini_training_service.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../core/utils/json_compat.dart';
import '../models/sport_model.dart';
import '../models/training_cycle_plan.dart';
import '../models/workout_session_model.dart';
import '../models/workout_day_model.dart';
import '../models/workout_template_model.dart';
import '../repositories/training_repository.dart';

const _firestoreTimeout = Duration(seconds: 8);

final periodizationServiceProvider = Provider<PeriodizationService>((ref) {
  final trainingRepository = ref.watch(trainingRepositoryProvider);
  final coach = ref.watch(geminiTrainingCoachProvider);
  return PeriodizationService(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
    trainingRepository,
    coach,
    ref.read(localStorageProvider),
  );
});

class PeriodizationService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final TrainingRepository _trainingRepository;
  final GeminiTrainingCoach _coach;
  final LocalStorageService _localStorage;
  static const _collection = 'training_cycle_plans';

  PeriodizationService(
    this._firestore,
    this._auth,
    this._trainingRepository,
    this._coach,
    this._localStorage,
  );

  String? _resolveUserId([String? userId]) {
    return userId ?? _auth.currentUser?.uid;
  }

  Future<List<TrainingCyclePlan>> getPlans({
    String? userId,
    String? sportId,
  }) async {
    final resolvedUserId = _resolveUserId(userId);
    if (resolvedUserId == null || resolvedUserId.isEmpty) return [];

    final plans = {
      for (final json in _localStorage.getAllJson(
        LocalStorageService.trainingPlanBoxName,
      ))
        if (json['user_id'] == resolvedUserId &&
            (sportId == null || json['sport_id'] == sportId))
          json['id'] as String: TrainingCyclePlan.fromJson(json),
    };
    final pending = _localStorage.getSyncEntries();

    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection(_collection)
          .where('user_id', isEqualTo: resolvedUserId);

      if (sportId != null) {
        query = query.where('sport_id', isEqualTo: sportId);
      }

      final timedSnapshot = await query.get().timeout(_firestoreTimeout);
      for (final doc in timedSnapshot.docs) {
        if (pending.containsKey('document:$_collection:${doc.id}')) continue;
        final plan = TrainingCyclePlan.fromJson(doc.data());
        plans[plan.id] = plan;
        await _localStorage.putJson(
          LocalStorageService.trainingPlanBoxName,
          plan.id,
          plan.toJson(),
        );
      }
    } catch (_) {
    }
    return plans.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> _savePlan(TrainingCyclePlan plan) async {
    final json = toJsonCompatibleMap(plan.toJson());
    await _localStorage.putJson(
      LocalStorageService.trainingPlanBoxName,
      plan.id,
      json,
    );
    await _localStorage.enqueueDocument(_collection, plan.id, json);
  }

  Future<void> addRoutine(
    TrainingCyclePlan plan,
    WorkoutTemplateModel routine,
  ) async {
    final ids = plan.templateIds.isEmpty ? [plan.templateId] : plan.templateIds;
    if (ids.contains(routine.id)) return;
    const weekdays = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    final json = plan.toJson();
    json['template_ids'] = [...ids, routine.id];
    if (!plan.planName.contains(routine.name)) {
      json['plan_name'] = '${plan.planName} + ${routine.name}';
    }
    for (final week in json['microcycles'] as List) {
      if (week['week_number'] < plan.currentWeek) continue;
      final days = week['scheduled_days'] as List;
      for (final extra in routine.days.where(
        (d) => !d.isRestDay && d.weekday != null,
      )) {
        final label = weekdays[extra.weekday! - 1];
        final day = days.where((d) => d['day_name'] == label).firstOrNull;
        if (day == null) {
          days.add(
            ScheduledWorkoutDay(
              dayName: label,
              workoutDayId: extra.id,
              workoutName: extra.name,
              trainingTypeIds: extra.trainingTypeIds,
              prescription: routine.name,
            ).toJson(),
          );
        } else {
          day['training_type_ids'] = {
            ...(day['training_type_ids'] as List).cast<String>(),
            ...extra.trainingTypeIds,
          }.toList();
          day['workout_name'] = '${day['workout_name']} + ${extra.name}';
        }
      }
    }
    await _savePlan(TrainingCyclePlan.fromJson(json));
  }

  Future<TrainingCyclePlan?> getActivePlan({
    String? userId,
    String? sportId,
  }) async {
    final plans = await getPlans(userId: userId, sportId: sportId);
    if (plans.isEmpty) return null;

    final active = plans.where((e) => e.status == 'active').toList();
    return active.firstOrNull;
  }

  Future<TrainingCyclePlan> generateAndSavePlan({
    String? userId,
    required SportModel sport,
    required WorkoutTemplateModel template,
    required String goal,
    required int totalWeeks,
    required String distributionLabel,
    List<WorkoutTemplateModel> additionalTemplates = const [],
  }) async {
    final resolvedUserId = _resolveUserId(userId);
    if (resolvedUserId == null || resolvedUserId.isEmpty) {
      throw StateError('Inicia sesión para guardar tu plan.');
    }

    final selectedTemplates =
        <WorkoutTemplateModel>[template, ...additionalTemplates].fold(
          <WorkoutTemplateModel>[],
          (result, item) {
            if (result.any((template) => template.id == item.id)) return result;
            return [...result, item];
          },
        );
    final combinedTemplate = _combineWeeklyTemplates(selectedTemplates);
    final plan = await _buildPlan(
      userId: resolvedUserId,
      sport: sport,
      template: combinedTemplate,
      goal: goal,
      totalWeeks: totalWeeks,
      distributionLabel: distributionLabel,
      templateIds: selectedTemplates.map((item) => item.id).toList(),
    );

    final existingPlans = await getPlans(userId: resolvedUserId);
    for (final existing in existingPlans) {
      if (existing.status == 'active' && existing.id != plan.id) {
        final archivedJson = existing.toJson()..['status'] = 'archived';
        await _savePlan(TrainingCyclePlan.fromJson(archivedJson));
      }
    }

    await _savePlan(plan);

    return plan;
  }

  Future<void> syncTemplateInActivePlan(WorkoutTemplateModel updated) async {
    final active = await getActivePlan();
    if (active == null) return;
    final ids = active.templateIds.isEmpty
        ? [active.templateId]
        : active.templateIds;
    final baseIds = ids.map(WorkoutRoutineModel.baseIdFor).toList();
    final updatedBaseId = WorkoutRoutineModel.baseIdFor(updated.id);
    if (!baseIds.contains(updatedBaseId)) return;

    await _rebuildActivePlanSchedule(active, ids);
  }

  Future<void> removeRoutineFromPlan(
    TrainingCyclePlan plan,
    String templateOrRoutineId,
  ) async {
    final ids = plan.templateIds.isEmpty ? [plan.templateId] : plan.templateIds;
    final targetBase = WorkoutRoutineModel.baseIdFor(templateOrRoutineId);
    final remaining = ids
        .where((id) => WorkoutRoutineModel.baseIdFor(id) != targetBase)
        .toList();
    if (remaining.isEmpty) return;
    await _rebuildActivePlanSchedule(plan, remaining);
  }

  Future<void> _rebuildActivePlanSchedule(
    TrainingCyclePlan plan,
    List<String> templateIds,
  ) async {
    final allTemplates = <String, WorkoutTemplateModel>{
      for (final t in _trainingRepository.getTemplates()) t.id: t,
      for (final r in _trainingRepository.getRoutines())
        r.id: r.toSessionTemplate(),
    };
    final selected = <WorkoutTemplateModel>[];
    for (final id in templateIds) {
      final resolved = allTemplates[id] ??
          allTemplates[WorkoutRoutineModel.baseIdFor(id)];
      if (resolved != null && !selected.any((item) => item.id == resolved.id)) {
        selected.add(resolved);
      }
    }
    if (selected.isEmpty) return;

    final combined = _combineWeeklyTemplates(selected);
    const weekdayNames = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    final json = plan.toJson();
    json['template_id'] = selected.first.id;
    json['template_ids'] = selected.map((e) => e.id).toList();
    json['plan_name'] = selected.map((e) => e.name).join(' + ');
    for (final week in (json['microcycles'] as List)) {
      if ((week['week_number'] as num).toInt() < plan.currentWeek) continue;
      final isDeload = week['is_deload'] == true;
      final defaultPrescription = isDeload
          ? 'Reducir volumen 25% y priorizar técnica/velocidad.'
          : 'Mantener RIR 1-3 y progresar carga o reps si la sesión se completa sólida.';
      week['scheduled_days'] = combined.days.map((day) {
        final weekdayIndex = ((day.weekday ?? 1) - 1).clamp(0, 6);
        return ScheduledWorkoutDay(
          dayName: weekdayNames[weekdayIndex],
          workoutDayId: day.id,
          workoutName: day.name,
          trainingTypeIds: day.trainingTypeIds,
          prescription: day.isRestDay
              ? 'Recuperación, movilidad y sueño.'
              : defaultPrescription,
        ).toJson();
      }).toList();
    }
    await _savePlan(TrainingCyclePlan.fromJson(json));
  }

  Future<TrainingCyclePlan?> updatePlanProgressFromWorkout(
    WorkoutSessionModel workout, {
    double completionRate = 1,
    bool achievedPr = false,
    double recentAverageCompletionRate = 1,
    double recentPrRate = 0,
    double recentVolumeTrend = 0,
    double fatigueRiskScore = 0,
    String? recommendation,
    String? userId,
  }) async {
    final resolvedUserId = _resolveUserId(userId) ?? workout.userId;
    if (resolvedUserId.isEmpty) return null;

    final plans = await getPlans(userId: resolvedUserId);
    final routineBaseId = workout.routineId == null
        ? null
        : WorkoutRoutineModel.baseIdFor(workout.routineId!);
    final matchingPlans = plans.where(
      (plan) =>
          routineBaseId != null &&
          (plan.templateIds.isEmpty ? [plan.templateId] : plan.templateIds)
              .map(WorkoutRoutineModel.baseIdFor)
              .contains(routineBaseId) &&
          plan.status == 'active',
    );

    if (matchingPlans.isEmpty) {
      return null;
    }

    final plan = matchingPlans.first;
    final nextCompletedSessionCount = plan.completedSessionCount + 1;
    final derivedWeek =
        (nextCompletedSessionCount ~/ plan.expectedSessionsPerWeek) + 1;
    final completedWeeks =
        (nextCompletedSessionCount ~/ plan.expectedSessionsPerWeek);
    final completedMicrocycles = List<int>.generate(
      completedWeeks.clamp(0, plan.totalWeeks),
      (index) => index + 1,
    );
    final dateBasedWeek =
        (((DateTime.now().difference(plan.startDate).inDays) ~/ 7) + 1).clamp(
          1,
          plan.totalWeeks,
        );
    final expectedSessionsByNow = dateBasedWeek * plan.expectedSessionsPerWeek;
    final adherenceScore = expectedSessionsByNow == 0
        ? 1.0
        : (nextCompletedSessionCount / expectedSessionsByNow).clamp(0.0, 1.25);
    final status =
        nextCompletedSessionCount >=
            plan.totalWeeks * plan.expectedSessionsPerWeek
        ? 'completed'
        : 'active';
    final nextCurrentWeek = status == 'completed'
        ? plan.totalWeeks
        : derivedWeek.clamp(1, plan.totalWeeks);
    final weekJustClosed =
        nextCompletedSessionCount % plan.expectedSessionsPerWeek == 0;
    final sessionsIntoCurrentWeek = status == 'completed'
        ? plan.expectedSessionsPerWeek
        : ((nextCompletedSessionCount - 1) % plan.expectedSessionsPerWeek) + 1;

    final updatedPlan = TrainingCyclePlan(
      id: plan.id,
      userId: plan.userId,
      sportId: plan.sportId,
      templateId: plan.templateId,
      templateIds: plan.templateIds,
      planName: plan.planName,
      goal: plan.goal,
      distributionLabel: plan.distributionLabel,
      totalWeeks: plan.totalWeeks,
      startDate: plan.startDate,
      endDate: plan.endDate,
      status: status,
      generatedByAi: plan.generatedByAi,
      createdAt: plan.createdAt,
      currentWeek: nextCurrentWeek,
      expectedSessionsPerWeek: plan.expectedSessionsPerWeek,
      completedSessionCount: nextCompletedSessionCount,
      adherenceScore: adherenceScore,
      lastWorkoutAt: DateTime.now(),
      latestRecommendation:
          recommendation ??
          _buildAdaptiveRecommendation(
            week: nextCurrentWeek,
            completionRate: completionRate,
            achievedPr: achievedPr,
            isDeload: _isDeloadWeek(plan, nextCurrentWeek),
            adherenceScore: adherenceScore,
            weekJustClosed: weekJustClosed,
            sessionsIntoCurrentWeek: sessionsIntoCurrentWeek,
            expectedSessionsPerWeek: plan.expectedSessionsPerWeek,
            planCompleted: status == 'completed',
            recentAverageCompletionRate: recentAverageCompletionRate,
            recentPrRate: recentPrRate,
            recentVolumeTrend: recentVolumeTrend,
            fatigueRiskScore: fatigueRiskScore,
          ),
      completedMicrocycles: completedMicrocycles,
      mesocycles: plan.mesocycles,
      microcycles: plan.microcycles,
    );

    await _savePlan(updatedPlan);

    return updatedPlan;
  }

  Future<TrainingCyclePlan> _buildPlan({
    required String userId,
    required SportModel sport,
    required WorkoutTemplateModel template,
    required String goal,
    required int totalWeeks,
    required String distributionLabel,
    List<String> templateIds = const [],
  }) async {
    final generated = _generateHeuristicPlan(
      userId: userId,
      sport: sport,
      template: template,
      goal: goal,
      totalWeeks: totalWeeks,
      distributionLabel: distributionLabel,
      templateIds: templateIds,
    );

    if (_coach.isConfigured) {
      final aiPlan = await _tryEnhanceWithAi(
        basePlan: generated,
        sport: sport,
        template: template,
        goal: goal,
      );
      if (aiPlan != null) return aiPlan;
    }

    return generated;
  }

  Future<TrainingCyclePlan?> _tryEnhanceWithAi({
    required TrainingCyclePlan basePlan,
    required SportModel sport,
    required WorkoutTemplateModel template,
    required String goal,
  }) async {
    try {
      final suggestion = await _coach.generatePeriodizedPlan(
        sportName: sport.name,
        goal: goal,
        totalWeeks: basePlan.totalWeeks,
        distributionLabel: basePlan.distributionLabel,
        workoutDays: template.days
            .map(
              (day) => {
                'id': day.id,
                'name': day.name,
                'weekday': day.weekday,
                'is_rest_day': day.isRestDay,
                'training_type_ids': day.trainingTypeIds,
              },
            )
            .toList(),
      );

      final mesocycles = (suggestion['mesocycles'] as List<dynamic>? ?? [])
          .map(
            (e) => MesocyclePlan.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      final microcycles = (suggestion['microcycles'] as List<dynamic>? ?? [])
          .map(
            (e) => MicrocyclePlan.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();

      if (mesocycles.isEmpty || microcycles.isEmpty) {
        return null;
      }
      final allowedDays = template.days
          .where((day) => !day.isRestDay)
          .map((day) => day.id)
          .toSet();
      final weekNumbers = microcycles.map((week) => week.weekNumber).toSet();
      if (microcycles.length != basePlan.totalWeeks ||
          List.generate(
            basePlan.totalWeeks,
            (index) => index + 1,
          ).any((week) => !weekNumbers.contains(week)) ||
          microcycles.any(
            (week) => week.scheduledDays.any(
              (day) => !allowedDays.contains(day.workoutDayId),
            ),
          )) {
        return null;
      }

      return TrainingCyclePlan(
        id: basePlan.id,
        userId: basePlan.userId,
        sportId: basePlan.sportId,
        templateId: basePlan.templateId,
        templateIds: basePlan.templateIds,
        planName: basePlan.planName,
        goal: basePlan.goal,
        distributionLabel: basePlan.distributionLabel,
        totalWeeks: basePlan.totalWeeks,
        startDate: basePlan.startDate,
        endDate: basePlan.endDate,
        status: basePlan.status,
        generatedByAi: true,
        createdAt: basePlan.createdAt,
        currentWeek: basePlan.currentWeek,
        expectedSessionsPerWeek: basePlan.expectedSessionsPerWeek,
        completedSessionCount: basePlan.completedSessionCount,
        adherenceScore: basePlan.adherenceScore,
        lastWorkoutAt: basePlan.lastWorkoutAt,
        latestRecommendation: basePlan.latestRecommendation,
        completedMicrocycles: basePlan.completedMicrocycles,
        mesocycles: mesocycles,
        microcycles: microcycles,
      );
    } catch (_) {
      return null;
    }
  }

  TrainingCyclePlan _generateHeuristicPlan({
    required String userId,
    required SportModel sport,
    required WorkoutTemplateModel template,
    required String goal,
    required int totalWeeks,
    required String distributionLabel,
    List<String> templateIds = const [],
  }) {
    final now = DateTime.now();
    final mesocycleSize = totalWeeks >= 8 ? 4 : 3;
    final mesocycles = <MesocyclePlan>[];
    final microcycles = <MicrocyclePlan>[];

    final focusPattern = <String>[
      'Base técnica',
      'Sobrecarga progresiva',
      'Intensificación',
      'Descarga y consolidación',
    ];

    final weeks = totalWeeks < 4 ? 4 : totalWeeks;
    for (var week = 1; week <= weeks; week++) {
      final phaseIndex = (week - 1) % mesocycleSize;
      final focus = focusPattern[phaseIndex.clamp(0, focusPattern.length - 1)];
      final isDeload = phaseIndex == mesocycleSize - 1;
      final intensity = isDeload
          ? '65-72%'
          : phaseIndex == 2
          ? '80-88%'
          : '72-80%';
      final prescription = isDeload
          ? 'Reducir volumen 25% y priorizar técnica/velocidad.'
          : 'Mantener RIR 1-3 y progresar carga o reps si la sesión se completa sólida.';

      microcycles.add(
        MicrocyclePlan(
          id: const Uuid().v4(),
          weekNumber: week,
          name: 'Semana $week',
          focus: focus,
          objectiveSummary:
              '$goal · $intensity · ${isDeload ? "descarga" : "progresión"}',
          isDeload: isDeload,
          scheduledDays: template.days.map((day) {
            const canonicalWeekdays = [
              'Lunes',
              'Martes',
              'Miércoles',
              'Jueves',
              'Viernes',
              'Sábado',
              'Domingo',
            ];
            final canonicalDayName =
                day.weekday != null && day.weekday! >= 1 && day.weekday! <= 7
                ? canonicalWeekdays[day.weekday! - 1]
                : day.name;
            return ScheduledWorkoutDay(
              dayName: canonicalDayName,
              workoutDayId: day.id,
              workoutName: day.name,
              trainingTypeIds: day.trainingTypeIds,
              prescription: day.isRestDay
                  ? 'Recuperación, movilidad y sueño.'
                  : prescription,
            );
          }).toList(),
        ),
      );
    }

    var mesocycleStart = 1;
    while (mesocycleStart <= weeks) {
      final mesocycleEnd = (mesocycleStart + mesocycleSize - 1) > weeks
          ? weeks
          : mesocycleStart + mesocycleSize - 1;
      final includesDeload = mesocycleEnd - mesocycleStart >= 2;
      mesocycles.add(
        MesocyclePlan(
          id: const Uuid().v4(),
          name: 'Mesociclo ${(mesocycles.length) + 1}',
          focus: includesDeload ? 'Acumulación + descarga' : 'Acumulación',
          startWeek: mesocycleStart,
          endWeek: mesocycleEnd,
          targetVolume: includesDeload ? 0.82 : 0.94,
          targetIntensity: includesDeload ? 0.76 : 0.84,
          includesDeload: includesDeload,
        ),
      );
      mesocycleStart = mesocycleEnd + 1;
    }

    return TrainingCyclePlan(
      id: const Uuid().v4(),
      userId: userId,
      sportId: sport.id,
      templateId: template.id,
      templateIds: templateIds.isEmpty ? [template.id] : templateIds,
      planName: '${sport.name}: ${template.name}',
      goal: goal,
      distributionLabel: distributionLabel,
      totalWeeks: weeks,
      startDate: now,
      endDate: now.add(Duration(days: weeks * 7)),
      status: 'active',
      generatedByAi: false,
      createdAt: now,
      currentWeek: 1,
      expectedSessionsPerWeek: _parseSessionsPerWeek(distributionLabel),
      completedSessionCount: 0,
      adherenceScore: 1,
      lastWorkoutAt: null,
      latestRecommendation:
          'Empieza con foco técnico y registra todas tus series.',
      completedMicrocycles: const [],
      mesocycles: mesocycles,
      microcycles: microcycles,
    );
  }

  WorkoutTemplateModel _combineWeeklyTemplates(
    List<WorkoutTemplateModel> templates,
  ) {
    assert(templates.isNotEmpty);
    const names = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    final primary = templates.first;
    final sports = templates
        .expand(
          (template) => template.sportIds.isEmpty
              ? [template.sportId]
              : template.sportIds,
        )
        .toSet()
        .toList();
    return WorkoutTemplateModel(
      id: primary.id,
      name: templates.map((template) => template.name).join(' + '),
      sportId: primary.sportId,
      sportIds: sports,
      days: List.generate(7, (index) {
        final weekday = index + 1;
        final sourceDays = templates
            .expand((template) => template.days)
            .where((day) => day.weekday == weekday)
            .toList();
        final typeIds = sourceDays
            .expand((day) => day.trainingTypeIds)
            .toSet()
            .toList();
        final activeNames = sourceDays
            .where((day) => !day.isRestDay && day.name.trim().isNotEmpty)
            .map((day) => day.name.trim())
            .toSet()
            .toList();
        final combinedName = activeNames.isEmpty
            ? names[index]
            : activeNames.join(' + ');
        final exercises = sourceDays.expand((day) => day.exercises).toList();
        return WorkoutDayModel(
          id: '${primary.id}-weekday-$weekday',
          name: combinedName,
          weekday: weekday,
          isRestDay: typeIds.isEmpty,
          trainingTypeIds: typeIds,
          exercises: exercises,
        );
      }),
    );
  }

  TrainingCyclePlan createSuggestedPlanForSport(SportModel sport) {
    final resolvedUserId = _resolveUserId();
    if (resolvedUserId == null || resolvedUserId.isEmpty) {
      throw StateError('Inicia sesión para guardar tu plan.');
    }
    final templates = _trainingRepository.getTemplates();
    final template = templates.isEmpty
        ? WorkoutTemplateModel(
            id: 'draft-template-${sport.id}',
            name: 'Base ${sport.name}',
            sportId: sport.id,
            days: [
              WorkoutDayModel(id: 'draft-day-1', name: 'Sesión principal'),
              const WorkoutDayModel(
                id: 'draft-day-2',
                name: 'Recuperación',
                isRestDay: true,
              ),
            ],
          )
        : templates.firstWhere(
            (element) => element.sportId == sport.id,
            orElse: () => templates.first,
          );

    return _generateHeuristicPlan(
      userId: resolvedUserId,
      sport: sport,
      template: template,
      goal: 'Mejorar rendimiento general',
      totalWeeks: 8,
      distributionLabel: '3 sesiones por semana',
    );
  }

  int _parseSessionsPerWeek(String distributionLabel) {
    final match = RegExp(r'(\d+)').firstMatch(distributionLabel);
    if (match != null) {
      return int.tryParse(match.group(1) ?? '') ?? 3;
    }
    if (distributionLabel.toLowerCase().contains('upper / lower / ppl') ||
        distributionLabel.toLowerCase().contains('upper lower ppl')) {
      return 5;
    }
    if (distributionLabel.toLowerCase().contains('push / pull / legs')) {
      return 3;
    }
    if (distributionLabel.toLowerCase().contains('upper / lower')) {
      return 4;
    }
    return 3;
  }

  String _buildAdaptiveRecommendation({
    required int week,
    required double completionRate,
    required bool achievedPr,
    required bool isDeload,
    required double adherenceScore,
    required bool weekJustClosed,
    required int sessionsIntoCurrentWeek,
    required int expectedSessionsPerWeek,
    required bool planCompleted,
    required double recentAverageCompletionRate,
    required double recentPrRate,
    required double recentVolumeTrend,
    required double fatigueRiskScore,
  }) {
    if (planCompleted) {
      return 'Ciclo cerrado: revisa tus métricas, consolida recuperación y prepara el siguiente bloque con nuevos objetivos.';
    }
    if (isDeload) {
      return 'Semana $week en descarga: baja volumen, mantén intención técnica y usa la sesión para llegar fresco al siguiente bloque.';
    }
    if (fatigueRiskScore >= 0.75) {
      return 'Fatiga alta detectada: reduce carga 5-8%, recorta accesorios y considera adelantar una descarga breve si la siguiente sesión también cae.';
    }
    if (weekJustClosed && adherenceScore < 0.85) {
      return 'Semana $week cerrada con adherencia baja: conserva ejercicios base y recorta accesorios para recuperar consistencia.';
    }
    if (recentAverageCompletionRate < 0.72 && recentVolumeTrend > 0.15) {
      return 'La carga viene subiendo más rápido que tu tolerancia: mantén ejercicios base, baja volumen total y recupera ejecución antes de intensificar.';
    }
    if (recentPrRate >= 0.5 &&
        recentAverageCompletionRate >= 0.85 &&
        recentVolumeTrend >= -0.05 &&
        recentVolumeTrend <= 0.18) {
      return 'Respuesta muy positiva del bloque: puedes intensificar el ejercicio principal con una subida moderada de carga o menos RIR.';
    }
    if (weekJustClosed && achievedPr) {
      return 'Bloque semanal cerrado con buen rendimiento: sube carga 2-5% o añade 1-2 repeticiones al ejercicio principal.';
    }
    if (adherenceScore > 1.05 && completionRate >= 0.85) {
      return 'Vas por delante del plan: mantén la técnica limpia y progresa con incrementos pequeños para evitar fatiga innecesaria.';
    }
    if (completionRate < 0.7 || adherenceScore < 0.85) {
      return 'Semana $week con margen de mejora: reduce fatiga, simplifica accesorios y completa $sessionsIntoCurrentWeek/$expectedSessionsPerWeek sesiones con técnica sólida.';
    }
    if (achievedPr) {
      return 'Semana $week sólida: lograste una nueva marca; considera subir carga 2-5% en el siguiente bloque.';
    }
    if (recentVolumeTrend < -0.18 && recentAverageCompletionRate >= 0.85) {
      return 'Tu volumen reciente cayó pero mantienes buena ejecución: reintroduce trabajo progresivamente para volver al objetivo del microciclo.';
    }
    return 'Semana $week estable: mantén progresión pequeña en carga o repeticiones si la técnica sigue limpia.';
  }

  bool _isDeloadWeek(TrainingCyclePlan plan, int week) {
    final matching = plan.microcycles.where(
      (element) => element.weekNumber == week,
    );
    if (matching.isEmpty) return false;
    return matching.first.isDeload;
  }
}

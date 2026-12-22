import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/gemini_quick_chat_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../ai_chat/presentation/widgets/quick_ai_chat_sheet.dart';
import '../../models/exercise_model.dart';
import '../../models/training_type_model.dart';
import '../../models/workout_day_model.dart';
import '../../models/workout_session_model.dart';
import '../../models/workout_template_model.dart';
import '../../providers/workout_session_provider.dart';
import '../../repositories/seed_data.dart';
import '../../repositories/training_repository.dart';
import 'exercise_picker_screen.dart';
import 'template_editor_screen.dart';
import 'workout_player_screen.dart';

class WorkoutProgramDetailScreen extends ConsumerWidget {
  const WorkoutProgramDetailScreen({
    super.key,
    required this.template,
    this.initialWeekday,
    this.isTodaySelected,
  });

  final WorkoutTemplateModel template;
  final int? initialWeekday;
  final bool? isTodaySelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(trainingRepositoryProvider);
    final types = repo.getTrainingTypes();
    final orderedDays = [...template.days]
      ..sort((a, b) => (a.weekday ?? 99).compareTo(b.weekday ?? 99));

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(
        title: Text(template.name),
        actions: [
          IconButton(
            tooltip: 'Chat rápido IA',
            icon: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xff40385d),
            ),
            onPressed: () =>
                showQuickAiChatSheet(context, initialMode: QuickAiMode.workout),
          ),
          IconButton(
            tooltip: 'Editar distribución semanal',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) {
                  final personal = repo
                      .getRoutines()
                      .where((r) => r.id == template.id)
                      .firstOrNull;
                  return personal == null
                      ? TemplateEditorScreen(initialTemplate: template)
                      : TemplateEditorScreen(initialRoutine: personal);
                },
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            template.description ?? 'Distribución semanal de entrenamiento.',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
          ...orderedDays.map(
            (day) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _dayCard(context, ref, day, types),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayCard(
    BuildContext context,
    WidgetRef ref,
    WorkoutDayModel day,
    List<TrainingTypeModel> allTypes,
  ) {
    final selectedTypes = allTypes
        .where((type) => day.trainingTypeIds.contains(type.id))
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          day.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (initialWeekday != null &&
                          day.weekday == initialWeekday) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xff40385d),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            (isTodaySelected ??
                                    initialWeekday == DateTime.now().weekday)
                                ? 'Hoy'
                                : 'Seleccionado',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  day.isRestDay
                      ? Icons.hotel_outlined
                      : Icons.directions_run_rounded,
                  color: day.isRestDay ? Colors.grey : Colors.blue,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (day.isRestDay)
              Text(
                'Recuperación programada',
                style: TextStyle(color: Colors.grey.shade600),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: selectedTypes
                    .map<Widget>((type) => Chip(label: Text(type.name)))
                    .toList(),
              ),
              const SizedBox(height: 12),
              Text(
                day.exercises.isEmpty
                    ? 'Elige los ejercicios para esta sesión.'
                    : '${day.exercises.length} ejercicios · ${day.exercises.fold<int>(0, (n, e) => n + e.sets.length)} series programadas',
                style: TextStyle(color: Colors.grey.shade700, height: 1.3),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => startDay(context, ref, template, day),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    day.exercises.isEmpty
                        ? 'Elegir ejercicios'
                        : 'Iniciar sesión',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static List<ExerciseModel> _resolveExercises(
    WidgetRef ref,
    Iterable<String> exerciseIds,
  ) {
    final repo = ref.read(trainingRepositoryProvider);
    final seedExercises = buildInitialTrainingSeedBundle().exercises;
    final exercises = [...repo.getExercises(), ...seedExercises];
    return exerciseIds
        .map(
          (id) => exercises.firstWhere(
            (exercise) => exercise.id == id,
            orElse: () => ExerciseModel(
              id: id,
              name: id,
              sportId: '',
              primaryMuscles: const [],
              secondaryMuscles: const [],
              trainingTypes: const [],
            ),
          ),
        )
        .toList();
  }

  static Future<void> startDay(
    BuildContext context,
    WidgetRef ref,
    WorkoutTemplateModel template,
    WorkoutDayModel day,
  ) async {
    if (day.isRestDay) return;

    final notifier = ref.read(workoutSessionProvider.notifier);
    final activeSession = ref.read(workoutSessionProvider);

    // 1. Si hay una sesión activa en segundo plano, nunca la sobrescribimos sin avisar.
    if (activeSession != null) {
      final totalSets = activeSession.exercises.fold<int>(
        0,
        (sum, e) => sum + e.sets.length,
      );
      final doneSets = activeSession.exercises.fold<int>(
        0,
        (sum, e) => sum + e.sets.where((s) => s.isCompleted).length,
      );
      final sameDay = activeSession.workoutDayId == day.id;
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Tienes una sesión en curso'),
          content: Text(
            '${activeSession.name ?? 'Sesión activa'} ($doneSets/$totalSets series completadas).\n\n'
            '${sameDay ? '¿Quieres retomarla donde la dejaste o guardarla antes de empezar otra?' : '¿Quieres volver a tu sesión activa o guardarla como borrador para iniciar esta?'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'pause_and_new'),
              child: const Text('Guardar actual e iniciar nueva'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'resume'),
              child: const Text('Continuar actual'),
            ),
          ],
        ),
      );
      if (!context.mounted || choice == null || choice == 'cancel') return;
      if (choice == 'resume') {
        final resumeDay =
            notifier.activeDay ??
            WorkoutDayModel(
              id: activeSession.workoutDayId ?? day.id,
              name: activeSession.name ?? day.name,
              exercises: activeSession.exercises
                  .map((e) => ExerciseConfigModel(exerciseId: e.exerciseId))
                  .toList(),
            );
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WorkoutPlayerScreen(
              routineId: activeSession.routineId ?? template.id,
              routineName:
                  notifier.activeRoutineName ??
                  activeSession.name ??
                  '${template.name} · ${day.name}',
              day: resumeDay,
              exercisesDetails: _resolveExercises(
                ref,
                activeSession.exercises.map((e) => e.exerciseId),
              ),
              resumeActive: true,
            ),
          ),
        );
        return;
      }
      if (choice == 'pause_and_new') {
        await notifier.pauseCurrentIfActive();
        if (!context.mounted) return;
      }
    }

    // 2. Si existe una sesión guardada (pausada) para este día, ofrecer continuarla
    //    sin perderla ni borrarla al iniciar una nueva.
    final pausedDrafts = ref.read(localStorageProvider).getPausedWorkouts();
    final matchingDraft = pausedDrafts.where((draft) {
      final sessionMap = draft['session'];
      if (sessionMap is! Map) return false;
      final savedDayId = sessionMap['workout_day_id']?.toString();
      return savedDayId != null && savedDayId == day.id;
    }).firstOrNull;

    if (matchingDraft != null) {
      final savedSession = WorkoutSessionModel.fromJson(
        Map<String, dynamic>.from(matchingDraft['session'] as Map),
      );
      final totalSets = savedSession.exercises.fold<int>(
        0,
        (sum, e) => sum + e.sets.length,
      );
      final doneSets = savedSession.exercises.fold<int>(
        0,
        (sum, e) => sum + e.sets.where((s) => s.isCompleted).length,
      );
      final pendingSets = (totalSets - doneSets).clamp(0, totalSets);
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sesión guardada encontrada'),
          content: Text(
            'Ya tienes progreso guardado para ${day.name} ($doneSets/$totalSets series hechas · $pendingSets pendientes).\n\n'
            'Si inicias una nueva desde cero, tu sesión guardada se mantendrá a salvo en tus sesiones pendientes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'new_keep_draft'),
              child: const Text('Empezar nueva (conservar guardada)'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, 'resume_separate'),
              child: const Text('Lo pendiente aparte'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'resume_same'),
              child: const Text('Continuar guardada'),
            ),
          ],
        ),
      );
      if (!context.mounted || choice == null || choice == 'cancel') return;
      if (choice == 'resume_same' || choice == 'resume_separate') {
        notifier.resumeFromPausedDraft(
          matchingDraft,
          separateSession: choice == 'resume_separate',
        );
        final resumed = ref.read(workoutSessionProvider);
        if (resumed == null || !context.mounted) return;
        final resumedDay =
            notifier.activeDay ??
            day.copyWith(
              exercises: resumed.exercises
                  .map((e) => ExerciseConfigModel(exerciseId: e.exerciseId))
                  .toList(),
            );
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WorkoutPlayerScreen(
              routineId: resumed.routineId ?? template.id,
              routineName:
                  resumed.name ?? '${template.name} · ${day.name}',
              day: resumedDay,
              exercisesDetails: _resolveExercises(
                ref,
                resumed.exercises.map((e) => e.exerciseId),
              ),
              resumeActive: true,
            ),
          ),
        );
        return;
      }
    }

    final configs = day.exercises.isNotEmpty
        ? day.exercises
        : await Navigator.push<List<ExerciseConfigModel>>(
            context,
            MaterialPageRoute(
              builder: (_) => ExercisePickerScreen(
                trainingTypeIds: day.trainingTypeIds,
                initialExercises: day.exercises,
              ),
            ),
          );
    if (configs == null || configs.isEmpty || !context.mounted) return;
    final details = _resolveExercises(ref, configs.map((c) => c.exerciseId));
    final sessionDay = day.copyWith(exercises: configs);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutPlayerScreen(
          routineId: template.id,
          routineName: '${template.name} · ${day.name}',
          day: sessionDay,
          exercisesDetails: details,
        ),
      ),
    );
  }
}

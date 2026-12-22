import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/gemini_quick_chat_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../ai_chat/presentation/widgets/quick_ai_chat_sheet.dart';
import '../../models/exercise_model.dart';
import '../../models/sport_model.dart';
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

class WorkoutProgramDetailScreen extends ConsumerStatefulWidget {
  const WorkoutProgramDetailScreen({
    super.key,
    required this.template,
    this.sourceTemplates,
    this.initialWeekday,
    this.isTodaySelected,
  });

  final WorkoutTemplateModel template;
  final List<WorkoutTemplateModel>? sourceTemplates;
  final int? initialWeekday;
  final bool? isTodaySelected;

  @override
  ConsumerState<WorkoutProgramDetailScreen> createState() =>
      _WorkoutProgramDetailScreenState();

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


class _WorkoutProgramDetailScreenState
    extends ConsumerState<WorkoutProgramDetailScreen> {
  String? _sportFilterId;

  static const _weekdayNames = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  List<WorkoutTemplateModel> get _sources {
    final list = widget.sourceTemplates;
    if (list != null && list.isNotEmpty) return list;
    return [widget.template];
  }

  List<String> _sportIdsOf(
    WorkoutTemplateModel tpl,
    List<TrainingTypeModel> types,
  ) {
    final direct = (tpl.sportIds.isEmpty ? [tpl.sportId] : tpl.sportIds)
        .where((id) => id.trim().isNotEmpty)
        .toSet();
    if (direct.isNotEmpty) return direct.toList();
    final dayTypeIds = tpl.days.expand((d) => d.trainingTypeIds).toSet();
    return types
        .where((t) => dayTypeIds.contains(t.id) && t.sportId.trim().isNotEmpty)
        .map((t) => t.sportId)
        .toSet()
        .toList();
  }

  IconData _sportIcon(String? iconName) {
    return switch (iconName) {
      'fitness_center' => Icons.fitness_center_rounded,
      'accessibility_new' => Icons.accessibility_new_rounded,
      'sports_martial_arts' => Icons.sports_martial_arts_rounded,
      'directions_run' => Icons.directions_run_rounded,
      'self_improvement' => Icons.self_improvement_rounded,
      'bolt' => Icons.bolt_rounded,
      _ => Icons.sports_rounded,
    };
  }

  WorkoutDayModel? _resolveDay(WorkoutTemplateModel tpl, int weekday) {
    final day = tpl.days.where((d) => d.weekday == weekday).firstOrNull;
    if (day == null || day.isRestDay) return null;
    final lower = day.name.trim().toLowerCase();
    for (int i = 0; i < _weekdayNames.length; i++) {
      if (i + 1 == weekday) continue;
      final other = _weekdayNames[i].toLowerCase();
      if (lower.startsWith('$other:') || lower.startsWith('$other ')) {
        return null;
      }
    }
    return day;
  }

  String _cleanSessionTitle(String raw, String weekdayLabel) {
    var s = raw.trim();
    final prefix = '${weekdayLabel.toLowerCase()}:';
    if (s.toLowerCase().startsWith(prefix)) {
      s = s.substring(prefix.length).trim();
    }
    return s.isEmpty ? raw : s;
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final allSports = repo.getSports();
    final allTypes = repo.getTrainingTypes();
    final sources = _sources;
    final isCombined = sources.length > 1;

    final activeSports = <SportModel>[];
    final seenSportIds = <String>{};
    for (final tpl in sources) {
      for (final id in _sportIdsOf(tpl, allTypes)) {
        if (seenSportIds.add(id)) {
          final sport = allSports.where((s) => s.id == id).firstOrNull;
          if (sport != null) activeSports.add(sport);
        }
      }
    }

    final activeFilter =
        _sportFilterId != null &&
            activeSports.any((s) => s.id == _sportFilterId)
        ? _sportFilterId
        : null;
    final filteredSources = activeFilter == null
        ? sources
        : sources
            .where((t) => _sportIdsOf(t, allTypes).contains(activeFilter))
            .toList();

    int totalActiveDays = 0;
    int totalSessions = 0;
    for (int weekday = 1; weekday <= 7; weekday++) {
      final blocks = [
        for (final tpl in filteredSources)
          if (_resolveDay(tpl, weekday) != null) tpl,
      ];
      if (blocks.isNotEmpty) {
        totalActiveDays++;
        totalSessions += blocks.length;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6F5FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F5FA),
        surfaceTintColor: Colors.transparent,
        title: Text(
          isCombined ? 'Semana combinada' : widget.template.name,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E1B30),
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Chat rápido IA',
            icon: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFF5B48B8),
            ),
            onPressed: () =>
                showQuickAiChatSheet(context, initialMode: QuickAiMode.workout),
          ),
          if (!isCombined)
            IconButton(
              tooltip: 'Editar distribución semanal',
              icon: const Icon(Icons.edit_calendar_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) {
                    final personal = repo
                        .getRoutines()
                        .where((r) => r.id == widget.template.id)
                        .firstOrNull;
                    return personal == null
                        ? TemplateEditorScreen(initialTemplate: widget.template)
                        : TemplateEditorScreen(initialRoutine: personal);
                  },
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF222038),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    color: Color(0xFFCFC6FF),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeSports.isNotEmpty
                            ? activeSports.map((s) => s.name).join(' + ')
                            : widget.template.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$totalActiveDays días activos · $totalSessions ${totalSessions == 1 ? 'sesión' : 'sesiones'} en la semana',
                        style: const TextStyle(
                          color: Color(0xFFDCD9EC),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (activeSports.length > 1) ...[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: const Text('Todos'),
                      selected: activeFilter == null,
                      selectedColor: const Color(0xFF222038),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: activeFilter == null
                            ? Colors.white
                            : const Color(0xFF282339),
                      ),
                      onSelected: (_) => setState(() => _sportFilterId = null),
                    ),
                  ),
                  for (final sport in activeSports)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        avatar: Icon(
                          _sportIcon(sport.iconName),
                          size: 15,
                          color: activeFilter == sport.id
                              ? const Color(0xFFCFC6FF)
                              : const Color(0xFF5B48B8),
                        ),
                        label: Text(sport.name),
                        selected: activeFilter == sport.id,
                        selectedColor: const Color(0xFF222038),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: activeFilter == sport.id
                              ? Colors.white
                              : const Color(0xFF282339),
                        ),
                        onSelected: (_) => setState(
                          () => _sportFilterId = activeFilter == sport.id
                              ? null
                              : sport.id,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (int weekday = 1; weekday <= 7; weekday++)
            _buildDaySection(
              context: context,
              weekday: weekday,
              sources: filteredSources,
              allSports: allSports,
              allTypes: allTypes,
            ),
        ],
      ),
    );
  }

  Widget _buildDaySection({
    required BuildContext context,
    required int weekday,
    required List<WorkoutTemplateModel> sources,
    required List<SportModel> allSports,
    required List<TrainingTypeModel> allTypes,
  }) {
    final dayLabel = _weekdayNames[weekday - 1];
    final isSelectedDay =
        widget.initialWeekday != null && weekday == widget.initialWeekday;
    final entries = <(WorkoutTemplateModel, WorkoutDayModel)>[];
    for (final tpl in sources) {
      final resolved = _resolveDay(tpl, weekday);
      if (resolved != null) {
        entries.add((tpl, resolved));
      }
    }

    if (entries.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelectedDay
                ? const Color(0xFF5B48B8)
                : const Color(0xFFEAE7F4),
          ),
        ),
        child: Row(
          children: [
            Text(
              dayLabel,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF5E5970),
              ),
            ),
            if (isSelectedDay) ...[
              const SizedBox(width: 8),
              _dayTag(),
            ],
            const Spacer(),
            Icon(Icons.hotel_outlined, size: 15, color: Colors.grey.shade500),
            const SizedBox(width: 6),
            Text(
              'Descanso',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelectedDay
              ? const Color(0xFF5B48B8)
              : const Color(0xFFE3DFF2),
          width: isSelectedDay ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                dayLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E1B30),
                ),
              ),
              if (isSelectedDay) ...[
                const SizedBox(width: 8),
                _dayTag(),
              ],
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0EEFC),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${entries.length} ${entries.length == 1 ? 'sesión' : 'sesiones'}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF5B48B8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final (idx, entry) in entries.indexed) ...[
            if (idx > 0) const SizedBox(height: 8),
            _buildSportDayBlock(
              context: context,
              tpl: entry.$1,
              day: entry.$2,
              dayLabel: dayLabel,
              allSports: allSports,
              allTypes: allTypes,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSportDayBlock({
    required BuildContext context,
    required WorkoutTemplateModel tpl,
    required WorkoutDayModel day,
    required String dayLabel,
    required List<SportModel> allSports,
    required List<TrainingTypeModel> allTypes,
  }) {
    final sportIds = _sportIdsOf(tpl, allTypes);
    final sport = allSports
        .where((s) => sportIds.contains(s.id))
        .firstOrNull;
    final sportName = sport?.name ?? 'Entrenamiento';
    final totalSets = day.exercises.fold<int>(0, (n, e) => n + e.sets.length);

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9FE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFECE8F8)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFEDE9FE),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _sportIcon(sport?.iconName),
              size: 18,
              color: const Color(0xFF5B48B8),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sportName.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: Color(0xFF5B48B8),
                  ),
                ),
                Text(
                  _cleanSessionTitle(day.name, dayLabel),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E1B30),
                  ),
                ),
                Text(
                  day.exercises.isEmpty
                      ? 'Elige ejercicios al iniciar'
                      : '${day.exercises.length} ejercicios · $totalSets series',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF222038),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () =>
                WorkoutProgramDetailScreen.startDay(context, ref, tpl, day),
            child: const Text(
              'Entrenar',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayTag() {
    final isToday =
        widget.isTodaySelected ??
        widget.initialWeekday == DateTime.now().weekday;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF222038),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isToday ? 'Hoy' : 'Seleccionado',
        style: const TextStyle(
          color: Color(0xFFCFC6FF),
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

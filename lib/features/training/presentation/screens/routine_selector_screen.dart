import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../models/sport_model.dart';
import '../../models/workout_routine_model.dart';
import '../../models/workout_template_model.dart';
import '../../repositories/training_repository.dart';
import '../../services/periodization_service.dart';
import '../widgets/training_visuals.dart';
import 'dictate_routine_screen.dart';
import 'template_editor_screen.dart';

class RoutineSelectorScreen extends ConsumerStatefulWidget {
  const RoutineSelectorScreen({
    super.key,
    this.initialSportId,
    this.manageMode = false,
  });

  final String? initialSportId;
  final bool manageMode;

  @override
  ConsumerState<RoutineSelectorScreen> createState() =>
      _RoutineSelectorScreenState();
}

class _RoutineSelectorScreenState extends ConsumerState<RoutineSelectorScreen> {
  String? _sportId;

  @override
  void initState() {
    super.initState();
    _sportId = widget.initialSportId;
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final sports = repo.getSports();
    final routines = repo.getRoutines();
    final allTemplates = repo.getTemplates();
    _sportId ??= sports.firstOrNull?.id;
    final currentSport = sports
        .where((sport) => sport.id == _sportId)
        .firstOrNull;
    final currentVisual = sportVisualFor(sport: currentSport);
    final sportsById = {for (final s in sports) s.id: s};

    final templates = allTemplates.where((template) {
      final ids = template.sportIds.isEmpty
          ? [template.sportId]
          : template.sportIds;
      return ids.contains(_sportId);
    }).toList();

    final myRoutines = routines
        .where((routine) => routine.sportIds.contains(_sportId))
        .toList();

    return Scaffold(
      backgroundColor: TrainingTheme.bgCanvas,
      appBar: AppBar(
        backgroundColor: TrainingTheme.bgCanvas,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.manageMode ? 'Mis rutinas por deporte' : 'Elegir rutina',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: TrainingTheme.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Dictar nueva rutina con IA',
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: TrainingTheme.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.mic_rounded,
                size: 18,
                color: TrainingTheme.accentPurple,
              ),
            ),
            onPressed: _openDictation,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: sports.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final sport = sports[index];
                final selected = sport.id == _sportId;
                final visual = sportVisualFor(sport: sport);
                return Material(
                  color: selected ? visual.color : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _sportId = sport.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected
                              ? visual.color
                              : TrainingTheme.borderSoft,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            visual.icon,
                            size: 17,
                            color: selected ? Colors.white : visual.color,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            sport.name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : TrainingTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          if (currentSport != null)
            _buildSportContextBanner(
              currentSport,
              currentVisual,
              myRoutines.length,
              templates.length,
            ),
          const SizedBox(height: 20),
          _sectionHeader(
            title: 'Mis rutinas',
            count: myRoutines.length,
            subtitle: 'Copias personales editables',
          ),
          const SizedBox(height: 10),
          if (myRoutines.isEmpty)
            _buildEmptyRoutinesCard(currentSport, currentVisual)
          else
            ...myRoutines.map(
              (routine) => _buildRoutineCard(
                routine: routine,
                currentSport: currentSport,
                currentVisual: currentVisual,
                sportsById: sportsById,
              ),
            ),
          const SizedBox(height: 22),
          _sectionHeader(
            title: 'Plantillas base',
            count: templates.length,
            subtitle: 'Toca una para crear tu copia editable o actívala directo',
          ),
          const SizedBox(height: 10),
          if (templates.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: TrainingTheme.borderSoft),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.library_books_outlined,
                    color: TrainingTheme.textSecondary,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Aún no hay plantillas para este deporte. Puedes dictar una con IA arriba.',
                      style: TextStyle(
                        color: TrainingTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ...templates.map(
              (template) => _buildTemplateCard(
                template: template,
                currentSport: currentSport,
                currentVisual: currentVisual,
                sportsById: sportsById,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSportContextBanner(
    SportModel sport,
    SportVisual visual,
    int routineCount,
    int templateCount,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: visual.gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: visual.color.withValues(alpha: 0.2),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(visual.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sport.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      '$routineCount rutina(s) · $templateCount plantilla(s) listas',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (sport.description != null &&
              sport.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              sport.description!,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.82),
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Material(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _openDictation,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Dictar nueva rutina con IA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader({
    required String title,
    required int count,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: TrainingTheme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: TrainingTheme.accentSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: TrainingTheme.accentPurple,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 12.5,
            color: TrainingTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyRoutinesCard(SportModel? sport, SportVisual visual) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TrainingTheme.borderSoft),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: visual.softBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(visual.icon, color: visual.color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Aún no tienes una rutina personal en ${sport?.name ?? 'este deporte'}. Elige una plantilla abajo o dicta una con IA.',
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: TrainingTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoutineCard({
    required WorkoutRoutineModel routine,
    required SportModel? currentSport,
    required SportVisual currentVisual,
    required Map<String, SportModel> sportsById,
  }) {
    final activeDays = routine.days.where((d) => !d.isRestDay).length;
    final totalExercises = routine.days.fold<int>(
      0,
      (sum, d) => sum + d.exercises.length,
    );
    final extraSports = routine.sportIds
        .where((id) => id != _sportId)
        .map((id) => sportsById[id]?.name)
        .whereType<String>()
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TrainingTheme.borderSoft),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => widget.manageMode
            ? _editRoutine(routine)
            : Navigator.pop(context, routine),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: currentVisual.softBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: currentVisual.color,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          routine.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: TrainingTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$activeDays día(s) activos · $totalExercises ejercicios',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: TrainingTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (extraSports.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: TrainingTheme.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '+ ${extraSports.join(', ')}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: TrainingTheme.accentPurple,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              WeekDaysIndicator(
                days: routine.days,
                activeColor: currentVisual.color,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (currentSport != null)
                    Expanded(
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: currentVisual.softBg,
                          foregroundColor: currentVisual.color,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => _activateAsCurrentPlan(
                          currentSport,
                          routine.toSessionTemplate(),
                        ),
                        icon: const Icon(Icons.check_circle_outline, size: 17),
                        label: const Text(
                          'Activar plan',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Editar rutina',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF3F2FA),
                      foregroundColor: TrainingTheme.textPrimary,
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => _editRoutine(routine),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    tooltip: 'Eliminar rutina',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFFEF2F2),
                      foregroundColor: const Color(0xFFDC2626),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () => _deleteRoutine(routine),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTemplateCard({
    required WorkoutTemplateModel template,
    required SportModel? currentSport,
    required SportVisual currentVisual,
    required Map<String, SportModel> sportsById,
  }) {
    final activeDays = template.days.where((d) => !d.isRestDay).length;
    final totalExercises = template.days.fold<int>(
      0,
      (sum, d) => sum + d.exercises.length,
    );
    final ids = template.sportIds.isEmpty
        ? [template.sportId]
        : template.sportIds;
    final extraSports = ids
        .where((id) => id != _sportId)
        .map((id) => sportsById[id]?.name)
        .whereType<String>()
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TrainingTheme.borderSoft),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _createRoutine(template),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F2FA),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.auto_awesome_mosaic_outlined,
                      color: currentVisual.color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          template.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: TrainingTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          template.description ??
                              '$activeDays día(s) · $totalExercises ejercicios',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.3,
                            color: TrainingTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (extraSports.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: TrainingTheme.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '+ ${extraSports.join(', ')}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: TrainingTheme.accentPurple,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  WeekDaysIndicator(
                    days: template.days,
                    activeColor: currentVisual.color,
                  ),
                  const Spacer(),
                  Text(
                    '$activeDays días · $totalExercises ej.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: TrainingTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TrainingTheme.textPrimary,
                        side: const BorderSide(color: TrainingTheme.borderSoft),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _createRoutine(template),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text(
                        'Crear copia editable',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (currentSport != null) ...[
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: TrainingTheme.heroDark,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () =>
                          _activateAsCurrentPlan(currentSport, template),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text(
                        'Activar',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDictation() async {
    final created = await Navigator.push<WorkoutRoutineModel>(
      context,
      MaterialPageRoute(builder: (_) => const DictateRoutineScreen()),
    );
    if (!mounted) return;
    if (created != null) {
      setState(() {
        if (created.sportIds.isNotEmpty) {
          _sportId = created.sportIds.first;
        }
      });
      if (!widget.manageMode) {
        Navigator.pop(context, created);
      }
    }
  }

  Future<void> _activateAsCurrentPlan(
    SportModel sport,
    WorkoutTemplateModel template,
  ) async {
    final activeDays = template.days.where((d) => !d.isRestDay).length;
    try {
      await ref
          .read(periodizationServiceProvider)
          .generateAndSavePlan(
            sport: sport,
            template: template,
            goal: template.description ?? 'Seguir ${template.name}',
            totalWeeks: 8,
            distributionLabel: '$activeDays sesiones por semana',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${template.name}" activado como plan actual.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo activar el plan. Revisa tu sesión.'),
        ),
      );
    }
  }

  Future<void> _deleteRoutine(WorkoutRoutineModel routine) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar rutina'),
        content: Text('¿Eliminar "${routine.name}" de tus rutinas?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await ref.read(trainingRepositoryProvider).deleteRoutine(routine.id);
    if (mounted) setState(() {});
  }

  Future<void> _createRoutine(WorkoutTemplateModel template) async {
    final routine = WorkoutRoutineModel.fromTemplate(
      id: 'routine_${const Uuid().v4()}',
      template: template,
    );
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TemplateEditorScreen(initialRoutine: routine),
      ),
    );
    if (!mounted) return;
    final saved = ref
        .read(trainingRepositoryProvider)
        .getRoutines()
        .where((item) => item.id == routine.id)
        .firstOrNull;
    if (saved != null) Navigator.pop(context, saved);
  }

  Future<void> _editRoutine(WorkoutRoutineModel routine) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TemplateEditorScreen(initialRoutine: routine),
      ),
    );
    if (mounted) setState(() {});
  }
}

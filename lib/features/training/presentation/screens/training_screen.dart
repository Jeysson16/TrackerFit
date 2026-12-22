import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../../core/services/bootstrap_status.dart';
import '../../../../core/services/firebase_seed_service.dart';
import '../../../../core/services/health_connect_service.dart';
import '../../../../core/services/local_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profile/presentation/screens/health_sync_screen.dart';
import '../../models/exercise_model.dart';
import '../../models/sport_model.dart';
import '../../models/training_cycle_plan.dart';
import '../../models/workout_day_model.dart';
import '../../models/workout_routine_model.dart';
import '../../models/workout_session_model.dart';
import '../../models/workout_template_model.dart';
import '../../providers/workout_session_provider.dart';
import '../../repositories/seed_data.dart';
import '../../repositories/training_repository.dart';
import '../../services/periodization_service.dart';
import '../widgets/daily_training_hero_panel.dart';
import '../widgets/training_progress_widget.dart';
import '../widgets/training_visuals.dart';
import 'ai_periodization_screen.dart';
import 'dictate_routine_screen.dart';
import 'maintainers/exercise_maintainer_screen.dart';
import 'maintainers/muscle_group_maintainer_screen.dart';
import 'maintainers/sport_maintainer_screen.dart';
import 'maintainers/template_maintainer_screen.dart';
import 'maintainers/training_type_maintainer_screen.dart';
import 'routine_selector_screen.dart';
import 'template_editor_screen.dart';
import 'workout_player_screen.dart';
import 'workout_program_detail_screen.dart';
import 'workouts_stats_screen.dart';

String formatTrainingDateLabel(DateTime selectedDate, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final target = DateUtils.dateOnly(selectedDate);
  final diff = target.difference(today).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == -1) return 'Ayer';
  if (diff == 1) return 'Mañana';
  const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  return '${weekdays[target.weekday - 1]} ${target.day} ${months[target.month - 1]}';
}

class TrainingScreen extends ConsumerStatefulWidget {
  const TrainingScreen({super.key});

  @override
  ConsumerState<TrainingScreen> createState() => _TrainingScreenState();
}

class _TemplateSelectionSheet extends StatefulWidget {
  const _TemplateSelectionSheet({
    required this.templates,
    required this.sports,
    this.initialSelectedIds = const {},
  });

  final List<WorkoutTemplateModel> templates;
  final List<SportModel> sports;
  final Set<String> initialSelectedIds;

  @override
  State<_TemplateSelectionSheet> createState() =>
      _TemplateSelectionSheetState();
}

class _TemplateSelectionSheetState extends State<_TemplateSelectionSheet> {
  late final Set<String> _selectedIds;
  String? _sportFilterId;

  @override
  void initState() {
    super.initState();
    _selectedIds = {...widget.initialSelectedIds};
  }

  List<String> _sportIdsOf(WorkoutTemplateModel template) {
    return template.sportIds.isEmpty ? [template.sportId] : template.sportIds;
  }

  String _sportLabelsOf(WorkoutTemplateModel template) {
    final ids = _sportIdsOf(template);
    final names = ids
        .map(
          (id) => widget.sports
              .where((s) => s.id == id)
              .map((s) => s.name)
              .firstOrNull,
        )
        .whereType<String>()
        .toSet()
        .toList();
    return names.isEmpty ? 'General' : names.join(' + ');
  }

  @override
  Widget build(BuildContext context) {
    final sportsById = {for (final s in widget.sports) s.id: s};
    final availableSportIds = widget.templates.expand(_sportIdsOf).toSet();
    final filterSports = widget.sports
        .where((s) => availableSportIds.contains(s.id))
        .toList();
    final filteredTemplates = _sportFilterId == null
        ? widget.templates
        : widget.templates
              .where((t) => _sportIdsOf(t).contains(_sportFilterId))
              .toList();
    final selectedTemplates = widget.templates
        .where((t) => _selectedIds.contains(t.id))
        .toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: TrainingTheme.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.layers_rounded,
                    color: TrainingTheme.accentPurple,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Armar plan multi-deporte',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          color: TrainingTheme.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Text(
                        'Combina rutinas de uno o varios deportes en tu semana.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: TrainingTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (filterSports.length > 1) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _sportFilterPill(
                      label: 'Todos',
                      icon: Icons.grid_view_rounded,
                      color: TrainingTheme.accentPurple,
                      selected: _sportFilterId == null,
                      selectedCount: 0,
                      onTap: () => setState(() => _sportFilterId = null),
                    ),
                    for (final sport in filterSports)
                      Builder(
                        builder: (_) {
                          final visual = sportVisualFor(sport: sport);
                          final countForSport = selectedTemplates
                              .where((t) => _sportIdsOf(t).contains(sport.id))
                              .length;
                          return _sportFilterPill(
                            label: sport.name,
                            icon: visual.icon,
                            color: visual.color,
                            selected: _sportFilterId == sport.id,
                            selectedCount: countForSport,
                            onTap: () =>
                                setState(() => _sportFilterId = sport.id),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: filteredTemplates.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final template = filteredTemplates[index];
                  final selected = _selectedIds.contains(template.id);
                  final ids = _sportIdsOf(template);
                  final primarySport = sportsById[ids.first];
                  final visual = sportVisualFor(
                    sport: primarySport,
                    sportId: ids.first,
                  );
                  final activeDays = template.days
                      .where((day) => !day.isRestDay)
                      .length;
                  final totalExercises = template.days.fold<int>(
                    0,
                    (total, d) => total + d.exercises.length,
                  );
                  final extraSportNames = ids
                      .where((id) => id != _sportFilterId)
                      .map((id) => sportsById[id]?.name)
                      .whereType<String>()
                      .toList();
                  final showSportBadge =
                      _sportFilterId == null || extraSportNames.isNotEmpty;
                  final badgeText = _sportFilterId == null
                      ? _sportLabelsOf(template)
                      : '+ ${extraSportNames.join(', ')}';

                  return GestureDetector(
                    onTap: () => setState(
                      () => selected
                          ? _selectedIds.remove(template.id)
                          : _selectedIds.add(template.id),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFFAF8FF)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? visual.color
                              : TrainingTheme.borderSoft,
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: visual.softBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  visual.icon,
                                  size: 18,
                                  color: visual.color,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      template.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: TrainingTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$activeDays día(s) activos · $totalExercises ejercicios',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: TrainingTheme.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (showSportBadge)
                                Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: visual.softBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: visual.color,
                                    ),
                                  ),
                                ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? visual.color
                                      : const Color(0xFFF3F2FA),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  selected
                                      ? Icons.check_rounded
                                      : Icons.add_rounded,
                                  size: 15,
                                  color: selected
                                      ? Colors.white
                                      : TrainingTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          WeekDaysIndicator(
                            days: template.days,
                            activeColor: visual.color,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (selectedTemplates.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 30,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: selectedTemplates.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final tpl = selectedTemplates[index];
                    return Container(
                      padding: const EdgeInsets.only(left: 10, right: 4),
                      decoration: BoxDecoration(
                        color: TrainingTheme.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Text(
                              tpl.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: TrainingTheme.accentPurple,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () =>
                                setState(() => _selectedIds.remove(tpl.id)),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: TrainingTheme.accentPurple,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: TrainingTheme.heroDark,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _selectedIds.isEmpty
                    ? null
                    : () => Navigator.pop(
                        context,
                        widget.templates
                            .where(
                              (template) => _selectedIds.contains(template.id),
                            )
                            .toList(),
                      ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  'Entrenar con ${_selectedIds.length} rutina(s)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sportFilterPill({
    required String label,
    required IconData icon,
    required Color color,
    required bool selected,
    required int selectedCount,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: selected ? color : Colors.white,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? color : TrainingTheme.borderSoft,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: selected ? Colors.white : color),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : TrainingTheme.textPrimary,
                  ),
                ),
                if (selectedCount > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.24)
                          : color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$selectedCount',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrainingScreenState extends ConsumerState<TrainingScreen> {
  DateTime _selectedDate = DateTime.now();
  String? _selectedSportFilterId;
  int _currentRoutinePage = 0;
  final PageController _routinesPageController = PageController(
    viewportFraction: 0.93,
  );
  late Future<TrainingCyclePlan?> _plan;

  @override
  void initState() {
    super.initState();
    _plan = ref.read(periodizationServiceProvider).getActivePlan();
    trainingSyncRevision.addListener(_refreshView);
  }

  @override
  void dispose() {
    trainingSyncRevision.removeListener(_refreshView);
    _routinesPageController.dispose();
    super.dispose();
  }

  void _refreshView() {
    if (mounted) {
      setState(() {
        _plan = ref.read(periodizationServiceProvider).getActivePlan();
      });
    }
  }

  Future<void> _syncFromCloud() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        final repo = ref.read(trainingRepositoryProvider);
        await FirebaseSeedService(
          FirebaseFirestore.instance,
          repo,
        ).syncUserOverridesToLocal(uid);
        trainingSyncRevision.value++;
      }
    } catch (_) {}
    _refreshView();
  }

  Future<void> _chooseCurrentTemplate(
    List<WorkoutTemplateModel> templates, {
    Set<String> initialSelectedIds = const {},
  }) async {
    if (templates.isEmpty) return;
    final repo = ref.read(trainingRepositoryProvider);
    final sports = repo.getSports();
    final selected = await showModalBottomSheet<List<WorkoutTemplateModel>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: _TemplateSelectionSheet(
          templates: templates,
          sports: sports,
          initialSelectedIds: initialSelectedIds,
        ),
      ),
    );
    if (selected == null || selected.isEmpty || !mounted) return;

    if (sports.isEmpty) return;
    final selectedSportIds = selected
        .expand(
          (template) => template.sportIds.isEmpty
              ? [template.sportId]
              : template.sportIds,
        )
        .toSet();
    final sport = sports.firstWhere(
      (item) => selectedSportIds.contains(item.id),
      orElse: () => sports.first,
    );
    final activeDays = selected
        .expand((template) => template.days)
        .where((day) => !day.isRestDay)
        .map((day) => day.weekday ?? 0)
        .toSet()
        .length;
    try {
      final plan = await ref
          .read(periodizationServiceProvider)
          .generateAndSavePlan(
            sport: sport,
            template: selected.first,
            additionalTemplates: selected.skip(1).toList(),
            goal:
                'Seguir ${selected.map((template) => template.name).join(' + ')}',
            totalWeeks: 4,
            distributionLabel:
                '$activeDays sesiones por semana · ${selected.length} distribuciones',
          );
      _refreshView();
      if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WorkoutProgramDetailScreen(
              template: _combineTemplates(plan.templateId, selected),
              initialWeekday: _selectedDate.weekday,
              isTodaySelected: DateUtils.isSameDay(
                _selectedDate,
                DateTime.now(),
              ),
            ),
          ),
        );
        _refreshView();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo guardar el plan. Revisa tu conexión y sesión.',
            ),
          ),
        );
      }
    }
  }

  void _showAddMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Administrar Datos (Mantenedores)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.sports),
                title: const Text('Deportes'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SportMaintainerScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.fitness_center),
                title: const Text('Tipos de Entrenamiento'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TrainingTypeMaintainerScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.accessibility_new),
                title: const Text('Grupos Musculares'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const MuscleGroupMaintainerScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.list_alt),
                title: const Text('Ejercicios'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ExerciseMaintainerScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.library_books),
                title: const Text('Plantillas de Rutinas'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TemplateMaintainerScreen(),
                    ),
                  ).then((_) {
                    setState(() {});
                  });
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final activeSession = ref.watch(workoutSessionProvider);
    final resumedDraftId = ref.read(workoutSessionProvider.notifier).resumedDraftId;
    final pausedDrafts = ref
        .read(localStorageProvider)
        .getPausedWorkouts()
        .where(
          (d) =>
              activeSession == null ||
              (d['draft_id'] != resumedDraftId &&
                  (d['session'] as Map?)?['local_id'] != activeSession.localId),
        )
        .toList();

    final byId = <String, WorkoutTemplateModel>{
      for (final t in repo.getTemplates()) t.id: t,
      for (final r in repo.getRoutines()) r.id: r.toSessionTemplate(),
    };
    final templates = byId.values.toList();

    return Scaffold(
      backgroundColor: const Color(0xfff6f5fa),
      body: RefreshIndicator(
        onRefresh: _syncFromCloud,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildWeeklyStrip(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (activeSession != null)
                    _buildBackgroundSessionCard(activeSession),
                  for (final draft in pausedDrafts)
                    _buildPausedWorkoutCard(draft),
                  FutureBuilder<TrainingCyclePlan?>(
                    future: _plan,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return TextButton.icon(
                          onPressed: _refreshView,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Reintentar cargar el plan'),
                        );
                      }
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(28),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final plan = snapshot.data;
                      return plan == null
                          ? _buildEmptyPlanSection(templates: templates)
                          : _buildActivePlanSection(plan, templates);
                    },
                  ),
                  const SizedBox(height: 16),
                  const TrainingProgressWidget(),
                  const SizedBox(height: 16),
                  _buildQuickActions(),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _buildMoreSection(),
            const SizedBox(height: 48),
          ],
        ),
        ),
      ),
    );
  }

  String _formatMonthYear(DateTime date, {required bool compact}) {
    const monthsFull = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    const monthsShort = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    final m = compact
        ? monthsShort[date.month - 1]
        : monthsFull[date.month - 1];
    return '$m ${date.year}';
  }

  Widget _buildWeeklyStrip() {
    final monday = DateUtils.dateOnly(
      _selectedDate,
    ).subtract(Duration(days: _selectedDate.weekday - 1));
    const labels = ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do'];
    final locale = MaterialLocalizations.of(context);
    final compact = MediaQuery.sizeOf(context).width < 360;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _formatMonthYear(_selectedDate, compact: compact),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xff24232b),
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFE7E4F3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Semana anterior',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 32,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(
                        () => _selectedDate = _selectedDate.subtract(
                          const Duration(days: 7),
                        ),
                      ),
                      icon: const Icon(Icons.chevron_left, size: 19),
                    ),
                    Tooltip(
                      message:
                          DateUtils.isSameDay(_selectedDate, DateTime.now())
                          ? 'Fecha actual'
                          : 'Volver a hoy',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () =>
                            setState(() => _selectedDate = DateTime.now()),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 6,
                          ),
                          child: Text(
                            formatTrainingDateLabel(_selectedDate),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xff40385d),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Semana siguiente',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 32,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(
                        () => _selectedDate = _selectedDate.add(
                          const Duration(days: 7),
                        ),
                      ),
                      icon: const Icon(Icons.chevron_right, size: 19),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Administrar datos',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                visualDensity: VisualDensity.compact,
                onPressed: _showAddMenu,
                icon: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE7E4F3)),
                  ),
                  child: const Icon(
                    Icons.tune,
                    size: 18,
                    color: Color(0xff24232b),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final date = monday.add(Duration(days: i));
                      final selected = DateUtils.isSameDay(date, _selectedDate);
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: locale.formatFullDate(date),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Material(
                            color: selected
                                ? const Color(0xff40385d)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(13),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(13),
                              onTap: () => setState(() => _selectedDate = date),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: ExcludeSemantics(
                                  child: Column(
                                    children: [
                                      Text(
                                        labels[i],
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: selected
                                              ? Colors.white70
                                              : const Color(0xff5a5760),
                                        ),
                                      ),
                                      Text(
                                        '${date.day}',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: selected
                                              ? Colors.white
                                              : const Color(0xff24232b),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<ExerciseModel> _resolveDetailsForSession(WorkoutSessionModel session) {
    final repo = ref.read(trainingRepositoryProvider);
    final all = [
      ...repo.getExercises(),
      ...buildInitialTrainingSeedBundle().exercises,
    ];
    return session.exercises
        .map(
          (log) => all.firstWhere(
            (e) => e.id == log.exerciseId,
            orElse: () => ExerciseModel(
              id: log.exerciseId,
              name: log.exerciseId,
              sportId: '',
            ),
          ),
        )
        .toList();
  }

  Widget _buildBackgroundSessionCard(WorkoutSessionModel session) {
    final total = session.exercises.fold<int>(0, (s, e) => s + e.sets.length);
    final done = session.exercises.fold<int>(
      0,
      (s, e) => s + e.sets.where((set) => set.isCompleted).length,
    );
    final notifier = ref.read(workoutSessionProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        color: const Color(0xFF282339),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFF40385D),
                child: Icon(Icons.timer_outlined, color: Color(0xffcfc6ff)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Entrenamiento en curso',
                      style: TextStyle(
                        color: Color(0xffcfc6ff),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      session.name ?? 'Sesión activa',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '$done/$total series completadas',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xffcfc6ff),
                  foregroundColor: const Color(0xff282339),
                ),
                onPressed: () async {
                  final day =
                      notifier.activeDay ??
                      WorkoutDayModel(
                        id: session.workoutDayId ?? 'active',
                        name: session.name ?? 'Sesión',
                        exercises: session.exercises
                            .map(
                              (e) =>
                                  ExerciseConfigModel(exerciseId: e.exerciseId),
                            )
                            .toList(),
                      );
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => WorkoutPlayerScreen(
                        routineId: session.routineId ?? '',
                        routineName:
                            notifier.activeRoutineName ??
                            session.name ??
                            'Sesión',
                        day: day,
                        exercisesDetails: _resolveDetailsForSession(session),
                        resumeActive: true,
                      ),
                    ),
                  );
                  _refreshView();
                },
                child: const Text('Continuar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPausedWorkoutCard(Map<String, dynamic> draft) {
    final savedSession = WorkoutSessionModel.fromJson(
      Map<String, dynamic>.from(draft['session'] as Map),
    );
    final total = savedSession.exercises.fold<int>(
      0,
      (s, e) => s + e.sets.length,
    );
    final done = savedSession.exercises.fold<int>(
      0,
      (s, e) => s + e.sets.where((set) => set.isCompleted).length,
    );
    final pending = (total - done).clamp(0, total);
    final title =
        (draft['routine_name'] as String?) ??
        savedSession.name ??
        'Sesión guardada';

    Future<void> resume({required bool separate}) async {
      final notifier = ref.read(workoutSessionProvider.notifier);
      notifier.resumeFromPausedDraft(draft, separateSession: separate);
      final resumed = ref.read(workoutSessionProvider);
      if (resumed == null || !mounted) return;
      final day =
          notifier.activeDay ??
          WorkoutDayModel(
            id: resumed.workoutDayId ?? 'resumed',
            name: title,
            exercises: resumed.exercises
                .map((e) => ExerciseConfigModel(exerciseId: e.exerciseId))
                .toList(),
          );
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutPlayerScreen(
            routineId: resumed.routineId ?? '',
            routineName: resumed.name ?? title,
            day: day,
            exercisesDetails: _resolveDetailsForSession(resumed),
            resumeActive: true,
          ),
        ),
      );
      _refreshView();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        color: const Color(0xFFF0F9FF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFBAE6FD)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bookmark_added_outlined,
                    color: Color(0xFF0369A1),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sesión guardada: $title',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Descartar sesión guardada',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Descartar sesión guardada'),
                          content: Text(
                            '¿Eliminar el borrador guardado de "$title"?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Descartar'),
                            ),
                          ],
                        ),
                      );
                      if (confirm != true) return;
                      final draftId = draft['draft_id']?.toString();
                      if (draftId != null && draftId.isNotEmpty) {
                        await ref
                            .read(localStorageProvider)
                            .deletePausedWorkout(draftId);
                        try {
                          await FirebaseFirestore.instance
                              .collection('user_paused_workouts')
                              .doc(draftId)
                              .delete();
                        } catch (_) {}
                      } else {
                        await ref
                            .read(localStorageProvider)
                            .clearPausedWorkout();
                      }
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
              Text(
                '$done/$total series hechas · Quedan $pending series pendientes',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => resume(separate: false),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Continuar mismo tramo'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => resume(separate: true),
                    icon: const Icon(Icons.schedule_rounded, size: 18),
                    label: const Text('Lo pendiente aparte'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: _buildActionCard(
            title: 'Dictar rutina',
            subtitle: 'Crear con IA',
            icon: Icons.mic_rounded,
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DictateRoutineScreen()),
              );
              _refreshView();
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildActionCard(
            title: 'Plan IA',
            subtitle: 'Periodizar',
            icon: Icons.auto_awesome,
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AiPeriodizationScreen(),
                ),
              );
              _refreshView();
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildActionCard(
            title: 'Estadísticas',
            subtitle: 'Progreso real',
            icon: Icons.bar_chart_rounded,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WorkoutsStatsScreen()),
              );
            },
          ),
        ),
      ],
    );
  }

  List<String> _sportIdsOfTemplate(WorkoutTemplateModel template) {
    final direct = (template.sportIds.isEmpty
            ? [template.sportId]
            : template.sportIds)
        .where((id) => id.trim().isNotEmpty)
        .toSet();
    if (direct.isNotEmpty) return direct.toList();
    final types = ref.read(trainingRepositoryProvider).getTrainingTypes();
    final dayTypeIds = template.days
        .expand((d) => d.trainingTypeIds)
        .toSet();
    final inferred = types
        .where((t) => dayTypeIds.contains(t.id) && t.sportId.trim().isNotEmpty)
        .map((t) => t.sportId)
        .toSet()
        .toList();
    return inferred;
  }

  List<SportModel> _sportsForTemplate(
    WorkoutTemplateModel template,
    List<SportModel> allSports,
  ) {
    final ids = _sportIdsOfTemplate(template).toSet();
    final matched = allSports.where((s) => ids.contains(s.id)).toList();
    if (matched.isNotEmpty) return matched;
    return [SportModel(id: template.sportId, name: 'Entrenamiento')];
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

  String _dayNameForDate(DateTime date) {
    const names = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    return names[date.weekday - 1];
  }

  List<TrainedSessionEntry> _trainedSessionsForDate(
    DateTime date,
    HealthDailySnapshot? healthSnapshot,
  ) {
    final entries = <TrainedSessionEntry>[];
    final localWorkouts = ref
        .read(localStorageProvider)
        .getAllWorkouts()
        .where((w) => DateUtils.isSameDay(w.endTime ?? w.startTime, date))
        .toList();

    for (final w in localWorkouts) {
      final completedSets = w.exercises.fold<int>(
        0,
        (acc, ex) => acc + ex.sets.where((s) => s.isCompleted).length,
      );
      final durationMins = w.endTime != null
          ? w.endTime!.difference(w.startTime).inMinutes.clamp(1, 600)
          : 0;
      entries.add(
        TrainedSessionEntry(
          title: (w.name != null && w.name!.trim().isNotEmpty)
              ? w.name!.trim()
              : 'Entrenamiento',
          durationMinutes: durationMins,
          completedSets: completedSets,
          sourceLabel: 'Tracker',
        ),
      );
    }

    if (healthSnapshot != null) {
      for (final ext in healthSnapshot.recentWorkouts) {
        if (!DateUtils.isSameDay(ext.start, date)) continue;
        final isTrackerDuplicate =
            ext.sourceName == 'TrackerFit' && localWorkouts.isNotEmpty;
        if (isTrackerDuplicate) continue;
        entries.add(
          TrainedSessionEntry(
            title: ext.title,
            durationMinutes: ext.durationMinutes,
            caloriesBurned: ext.caloriesBurned,
            sourceLabel: ext.sourceName.isEmpty ? 'Google Fit' : ext.sourceName,
          ),
        );
      }
    }
    return entries;
  }

  Future<void> _openHealthSync() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HealthSyncScreen()),
    );
    if (!mounted) return;
    ref.invalidate(healthSyncStatusProvider);
    ref.invalidate(healthDailySnapshotProvider);
    ref.invalidate(
      healthSnapshotForDateProvider(DateUtils.dateOnly(_selectedDate)),
    );
    _refreshView();
  }

  Widget _buildEmptyPlanSection({
    required List<WorkoutTemplateModel> templates,
  }) {
    final selectedDay = DateUtils.dateOnly(_selectedDate);
    final isToday = DateUtils.isSameDay(selectedDay, DateTime.now());
    final healthStatus = ref.watch(healthSyncStatusProvider).valueOrNull;
    final healthSnapshot = isToday
        ? ref.watch(healthDailySnapshotProvider).valueOrNull
        : ref.watch(healthSnapshotForDateProvider(selectedDay)).valueOrNull;
    final trainedSessions = _trainedSessionsForDate(
      _selectedDate,
      healthSnapshot,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DailyTrainingHeroPanel(
          dayName: _dayNameForDate(_selectedDate),
          scheduledRoutines: const [],
          trainedSessions: trainedSessions,
          healthSnapshot: healthSnapshot,
          isHealthConnected: healthStatus?.isConnected ?? false,
          primaryActionLabel: templates.isEmpty ? null : 'Armar plan multi-deporte',
          onPrimaryAction: templates.isEmpty
              ? null
              : () => _chooseCurrentTemplate(templates),
          onOpenHealthSync: _openHealthSync,
        ),
        const SizedBox(height: 14),
        const Text(
          'Mis deportes y rutinas',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.event_note_outlined, color: Colors.black87),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Todavía no tienes rutinas activas',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                templates.isNotEmpty
                    ? 'Puedes combinar varios deportes y rutinas a la vez (por ejemplo Gimnasio o Calistenia + Karate).'
                    : 'Crea una distribución semanal: asigna tipos de entrenamiento a los días, incluso de varios deportes.',
                style: TextStyle(color: Colors.grey.shade700, height: 1.35),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: templates.isEmpty
                        ? null
                        : () => _chooseCurrentTemplate(templates),
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: const Text('Armar plan actual'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const RoutineSelectorScreen(manageMode: true),
                        ),
                      );
                      _refreshView();
                    },
                    icon: const Icon(Icons.category_outlined),
                    label: const Text('Ver por deporte'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.black),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivePlanSection(
    TrainingCyclePlan activePlan,
    List<WorkoutTemplateModel> templates,
  ) {
    final now = DateUtils.dateOnly(DateTime.now());
    final thisMonday = now.subtract(Duration(days: now.weekday - 1));
    final selectedMonday = DateUtils.dateOnly(
      _selectedDate,
    ).subtract(Duration(days: _selectedDate.weekday - 1));
    final previewWeek =
        activePlan.currentWeek +
        (selectedMonday.difference(thisMonday).inDays / 7).round();
    if (previewWeek < 1 || previewWeek > activePlan.totalWeeks) {
      return Card(
        child: ListTile(
          title: const Text('Semana fuera del plan'),
          subtitle: Text(activePlan.planName),
          trailing: TextButton(
            onPressed: () => setState(() => _selectedDate = DateTime.now()),
            child: const Text('Volver a hoy'),
          ),
        ),
      );
    }
    final boundedWeek = activePlan.microcycles.isEmpty
        ? previewWeek
        : previewWeek.clamp(1, activePlan.microcycles.length);
    final currentMicrocycle = activePlan.microcycles.isNotEmpty
        ? activePlan.microcycles[boundedWeek - 1]
        : null;
    final dayName = _dayNameForDate(_selectedDate);
    final repo = ref.read(trainingRepositoryProvider);
    final allSports = repo.getSports();
    final selectedIds = activePlan.templateIds.isEmpty
        ? [activePlan.templateId]
        : activePlan.templateIds;
    final baseIds = selectedIds.map(WorkoutRoutineModel.baseIdFor).toSet();
    final selectedTemplates = templates
        .where((t) => baseIds.contains(t.id))
        .map((base) {
          final legacyId = currentMicrocycle?.id;
          if (legacyId != null &&
              legacyId != base.id &&
              WorkoutRoutineModel.baseIdFor(legacyId) == base.id &&
              currentMicrocycle!.scheduledDays.every(
                (d) => d.exercises == null,
              )) {
            final legacy = repo.legacyWeek(legacyId);
            if (legacy != null) return base.copyWith(days: legacy.days);
          }
          return WorkoutRoutineModel.forMicrocycle(base, currentMicrocycle);
        })
        .toList();
    final combinedTemplate = selectedTemplates.isEmpty
        ? null
        : _combineTemplates(
            WorkoutRoutineModel.baseIdFor(activePlan.templateId),
            selectedTemplates,
          );

    final allDisplayedRoutines = selectedTemplates;

    final activeSports = <SportModel>[];
    final seenSportIds = <String>{};
    for (final tpl in allDisplayedRoutines) {
      for (final sport in _sportsForTemplate(tpl, allSports)) {
        if (seenSportIds.add(sport.id)) {
          activeSports.add(sport);
        }
      }
    }
    final activeSportFilterId =
        _selectedSportFilterId != null &&
            activeSports.any((s) => s.id == _selectedSportFilterId)
        ? _selectedSportFilterId
        : null;
    final visibleTemplates = activeSportFilterId == null
        ? allDisplayedRoutines
        : allDisplayedRoutines
            .where((t) => _sportIdsOfTemplate(t).contains(activeSportFilterId))
            .toList();

    final activeSession = ref.read(workoutSessionProvider);
    final pausedDrafts = ref.read(localStorageProvider).getPausedWorkouts();

    final scheduledSummaries = selectedTemplates.map((tpl) {
      final tplDay = _resolveDayForWeekday(tpl, _selectedDate.weekday);
      final sportNames = _sportsForTemplate(tpl, allSports)
          .map((s) => s.name)
          .toList();
      final isRest = tplDay == null || tplDay.isRestDay;
      final hasActive =
          tplDay != null &&
          activeSession != null &&
          activeSession.workoutDayId == tplDay.id;
      final hasSaved =
          tplDay != null &&
          pausedDrafts.any(
            (d) =>
                d['session'] is Map &&
                (d['session'] as Map)['workout_day_id'] == tplDay.id,
          );
      final actionLabel = !isRest && tplDay.exercises.isNotEmpty
          ? (hasActive
                ? 'Continuar'
                : hasSaved
                ? 'Retomar'
                : 'Iniciar')
          : 'Semana';
      return ScheduledRoutineSummary(
        routineId: tpl.id,
        routineName: tpl.name,
        sportNames: sportNames,
        sessionTitle: isRest ? 'Descanso' : tplDay.name,
        exerciseCount: tplDay?.exercises.length ?? 0,
        isRestDay: isRest,
        primaryActionLabel: actionLabel,
        onPrimaryAction: () async {
          if (!isRest && tplDay.exercises.isNotEmpty) {
            await WorkoutProgramDetailScreen.startDay(
              context,
              ref,
              tpl,
              tplDay,
            );
          } else {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WorkoutProgramDetailScreen(
                  template: tpl,
                  initialWeekday: _selectedDate.weekday,
                  isTodaySelected: DateUtils.isSameDay(
                    _selectedDate,
                    DateTime.now(),
                  ),
                ),
              ),
            );
          }
          _refreshView();
        },
      );
    }).toList();

    final selectedDayOnly = DateUtils.dateOnly(_selectedDate);
    final isToday = DateUtils.isSameDay(selectedDayOnly, DateTime.now());
    final healthStatus = ref.watch(healthSyncStatusProvider).valueOrNull;
    final healthSnapshot = isToday
        ? ref.watch(healthDailySnapshotProvider).valueOrNull
        : ref.watch(healthSnapshotForDateProvider(selectedDayOnly)).valueOrNull;
    final trainedSessions = _trainedSessionsForDate(
      _selectedDate,
      healthSnapshot,
    );

    final day = combinedTemplate?.days
        .where((d) => d.weekday == _selectedDate.weekday)
        .firstOrNull;
    final hasActiveForDay =
        day != null &&
        activeSession != null &&
        activeSession.workoutDayId == day.id;
    final hasSavedForDay =
        day != null &&
        pausedDrafts.any(
          (d) =>
              d['session'] is Map &&
              (d['session'] as Map)['workout_day_id'] == day.id,
        );
    final primaryActionLabel =
        day != null && !day.isRestDay && day.exercises.isNotEmpty
        ? (hasActiveForDay
              ? 'Continuar'
              : hasSavedForDay
              ? 'Retomar'
              : 'Iniciar')
        : 'Semana';
    final cycleTitle = activeSports.length > 1
        ? 'Ciclo · ${activeSports.map((s) => s.name).join(' + ')}'
        : selectedTemplates.isNotEmpty
        ? 'Ciclo · ${selectedTemplates.first.name}'
        : activePlan.planName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DailyTrainingHeroPanel(
          dayName: dayName,
          weekLabel: 'Semana $boundedWeek de ${activePlan.totalWeeks}',
          scheduledRoutines: scheduledSummaries,
          trainedSessions: trainedSessions,
          healthSnapshot: healthSnapshot,
          isHealthConnected: healthStatus?.isConnected ?? false,
          primaryActionLabel: combinedTemplate == null
              ? null
              : primaryActionLabel,
          onPrimaryAction: combinedTemplate == null
              ? null
              : () async {
                  if (day != null &&
                      !day.isRestDay &&
                      day.exercises.isNotEmpty) {
                    await WorkoutProgramDetailScreen.startDay(
                      context,
                      ref,
                      combinedTemplate,
                      day,
                    );
                  } else {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WorkoutProgramDetailScreen(
                          template: combinedTemplate,
                          initialWeekday: _selectedDate.weekday,
                          isTodaySelected: DateUtils.isSameDay(
                            _selectedDate,
                            DateTime.now(),
                          ),
                        ),
                      ),
                    );
                  }
                  _refreshView();
                },
          onOpenHealthSync: _openHealthSync,
        ),
        const SizedBox(height: 16),
        _buildMultiSportRoutinesSection(
          activePlan: activePlan,
          allTemplates: templates,
          selectedTemplates: selectedTemplates,
          allDisplayedRoutines: allDisplayedRoutines,
          visibleTemplates: visibleTemplates,
          activeSports: activeSports,
          allSports: allSports,
          activeSportFilterId: activeSportFilterId,
          baseIds: baseIds,
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE5E3F2)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              iconColor: const Color(0xFF5B48B8),
              collapsedIconColor: const Color(0xFF6B6580),
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0EEFC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.route_rounded,
                  color: Color(0xFF5B48B8),
                  size: 20,
                ),
              ),
              title: Text(
                cycleTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Color(0xFF1E1B30),
                  letterSpacing: -0.3,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Semana $boundedWeek/${activePlan.totalWeeks} · ${selectedTemplates.length} ${selectedTemplates.length == 1 ? 'rutina' : 'rutinas'} · ${activePlan.completedSessionCount} sesiones',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              children: [
                const Divider(height: 1, color: Color(0xFFEEEBF7)),
                const SizedBox(height: 12),
                if (combinedTemplate != null) ...[
                  Material(
                    color: const Color(0xFFF6F4FD),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => WorkoutProgramDetailScreen(
                              template: combinedTemplate,
                              initialWeekday: _selectedDate.weekday,
                              isTodaySelected: DateUtils.isSameDay(
                                _selectedDate,
                                DateTime.now(),
                              ),
                            ),
                          ),
                        );
                        _refreshView();
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 18,
                              color: Color(0xFF5B48B8),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Ver semana combinada',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Color(0xFF282339),
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: Color(0xFF5B48B8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (activePlan.mesocycles.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'FASES DEL CICLO',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Color(0xFF76708A),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final phase in activePlan.mesocycles) ...[
                    Builder(
                      builder: (_) {
                        final isCurrent =
                            boundedWeek >= phase.startWeek &&
                            boundedWeek <= phase.endWeek;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? const Color(0xFFF0EEFC)
                                : const Color(0xFFFAF9FE),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isCurrent
                                  ? const Color(0xFFD2C9FA)
                                  : const Color(0xFFEEEBF7),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isCurrent
                                      ? const Color(0xFF5B48B8)
                                      : const Color(0xFFC8C2DA),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  phase.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isCurrent
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isCurrent
                                        ? const Color(0xFF1E1B30)
                                        : const Color(0xFF5E5970),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Sem ${phase.startWeek}–${phase.endWeek}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isCurrent
                                      ? const Color(0xFF5B48B8)
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF222038),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _chooseCurrentTemplate(
                      templates,
                      initialSelectedIds: baseIds,
                    ),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                    label: const Text(
                      'Cambiar plan actual',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: const Color(0xFFF0EEFC),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _addRoutineToPlan(activePlan),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 11,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.playlist_add_rounded,
                                  size: 18,
                                  color: Color(0xFF3F3184),
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Agregar rutina',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Color(0xFF3F3184),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RoutineSelectorScreen(
                                  manageMode: true,
                                ),
                              ),
                            );
                            _refreshView();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFDCD8EC),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.category_outlined,
                                  size: 17,
                                  color: Color(0xFF282339),
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Por deporte',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Color(0xFF282339),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMultiSportRoutinesSection({
    required TrainingCyclePlan activePlan,
    required List<WorkoutTemplateModel> allTemplates,
    required List<WorkoutTemplateModel> selectedTemplates,
    required List<WorkoutTemplateModel> allDisplayedRoutines,
    required List<WorkoutTemplateModel> visibleTemplates,
    required List<SportModel> activeSports,
    required List<SportModel> allSports,
    required String? activeSportFilterId,
    required Set<String> baseIds,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Mis deportes y rutinas',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E1B30),
                  letterSpacing: -0.3,
                ),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF5B48B8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => _chooseCurrentTemplate(
                allTemplates,
                initialSelectedIds: baseIds,
              ),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: const Text(
                'Combinar',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              if (activeSports.length > 1)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('Todos (${allDisplayedRoutines.length})'),
                    selected: activeSportFilterId == null,
                    selectedColor: const Color(0xFF222038),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: activeSportFilterId == null
                          ? Colors.white
                          : const Color(0xFF282339),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedSportFilterId = null;
                        _currentRoutinePage = 0;
                      });
                      if (_routinesPageController.hasClients) {
                        _routinesPageController.jumpToPage(0);
                      }
                    },
                  ),
                ),
              for (final sport in activeSports)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    avatar: Icon(
                      _sportIcon(sport.iconName),
                      size: 15,
                      color: activeSportFilterId == sport.id
                          ? const Color(0xFFCFC6FF)
                          : const Color(0xFF5B48B8),
                    ),
                    label: Text(sport.name),
                    selected: activeSportFilterId == sport.id,
                    selectedColor: const Color(0xFF222038),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: activeSportFilterId == sport.id
                          ? Colors.white
                          : const Color(0xFF282339),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedSportFilterId =
                            activeSportFilterId == sport.id ? null : sport.id;
                        _currentRoutinePage = 0;
                      });
                      if (_routinesPageController.hasClients) {
                        _routinesPageController.jumpToPage(0);
                      }
                    },
                  ),
                ),
              ActionChip(
                avatar: const Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: Color(0xFF5B48B8),
                ),
                label: const Text(
                  'Agregar deporte/rutina',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF5B48B8),
                  ),
                ),
                backgroundColor: const Color(0xFFF0EEFC),
                side: const BorderSide(color: Color(0xFFDCD6FA)),
                onPressed: () => _addRoutineToPlan(activePlan),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (visibleTemplates.length <= 1)
          for (final tpl in visibleTemplates)
            _buildRoutineSportCard(
              activePlan: activePlan,
              tpl: tpl,
              allSports: allSports,
              inActivePlan: baseIds.contains(tpl.id),
              canRemove:
                  baseIds.contains(tpl.id) && selectedTemplates.length > 1,
            )
        else ...[
          SizedBox(
            height: 148,
            child: PageView.builder(
              controller: _routinesPageController,
              padEnds: false,
              itemCount: visibleTemplates.length,
              onPageChanged: (index) =>
                  setState(() => _currentRoutinePage = index),
              itemBuilder: (context, index) {
                final tpl = visibleTemplates[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _buildRoutineSportCard(
                    activePlan: activePlan,
                    tpl: tpl,
                    allSports: allSports,
                    inActivePlan: baseIds.contains(tpl.id),
                    canRemove:
                        baseIds.contains(tpl.id) &&
                        selectedTemplates.length > 1,
                    inCarousel: true,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < visibleTemplates.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: _currentRoutinePage.clamp(
                            0,
                            visibleTemplates.length - 1,
                          ) ==
                          i
                      ? 18
                      : 6,
                  decoration: BoxDecoration(
                    color:
                        _currentRoutinePage.clamp(
                              0,
                              visibleTemplates.length - 1,
                            ) ==
                            i
                        ? const Color(0xFF5B48B8)
                        : const Color(0xFFD5D0E6),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildRoutineSportCard({
    required TrainingCyclePlan activePlan,
    required WorkoutTemplateModel tpl,
    required List<SportModel> allSports,
    required bool inActivePlan,
    required bool canRemove,
    bool inCarousel = false,
  }) {
    final tplSports = _sportsForTemplate(tpl, allSports);
    final primarySport = tplSports.first;
    final tplDay = _resolveDayForWeekday(tpl, _selectedDate.weekday);
    final isRest = tplDay == null || tplDay.isRestDay;
    final exCount = tplDay?.exercises.length ?? 0;

    return Container(
      margin: EdgeInsets.only(bottom: inCarousel ? 2 : 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isRest ? const Color(0xFFE9E7F2) : const Color(0xFFD6CFF8),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF19152B).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  _sportIcon(primarySport.iconName),
                  size: 19,
                  color: const Color(0xFF5B48B8),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tplSports
                                .map((s) => s.name)
                                .join(' · ')
                                .toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: Color(0xFF5B48B8),
                            ),
                          ),
                        ),
                        if (!inActivePlan) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F0FF),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Guardada',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF5B48B8),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      tpl.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E1B30),
                      ),
                    ),
                  ],
                ),
              ),
              if (!inActivePlan)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF5B48B8),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () async {
                    await ref
                        .read(periodizationServiceProvider)
                        .addRoutine(activePlan, tpl);
                    _refreshView();
                  },
                  child: const Text(
                    '+ Al plan',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
              IconButton(
                tooltip: 'Editar rutina',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: Color(0xFF5B48B8),
                ),
                onPressed: () => _editActiveRoutine(tpl),
              ),
              if (canRemove)
                IconButton(
                  tooltip: 'Quitar del plan',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFF8A849D),
                  ),
                  onPressed: () async {
                    await ref
                        .read(periodizationServiceProvider)
                        .removeRoutineFromPlan(activePlan, tpl.id);
                    _refreshView();
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF9FE),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFEEEBF7)),
            ),
            child: Row(
              children: [
                Icon(
                  isRest
                      ? Icons.hotel_outlined
                      : Icons.play_circle_outline_rounded,
                  size: 18,
                  color: isRest
                      ? Colors.grey.shade500
                      : const Color(0xFF5B48B8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isRest ? 'Descanso programado' : tplDay.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isRest
                              ? Colors.grey.shade600
                              : const Color(0xFF1E1B30),
                        ),
                      ),
                      Text(
                        isRest
                            ? '${tpl.days.where((d) => !d.isRestDay).length} días activos en la semana'
                            : exCount > 0
                            ? '$exCount ejercicios programados'
                            : 'Elige ejercicios al iniciar',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (!isRest)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF222038),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () async {
                      await WorkoutProgramDetailScreen.startDay(
                        context,
                        ref,
                        tpl,
                        tplDay,
                      );
                      _refreshView();
                    },
                    child: const Text(
                      'Entrenar',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF5B48B8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkoutProgramDetailScreen(
                            template: tpl,
                            initialWeekday: _selectedDate.weekday,
                            isTodaySelected: DateUtils.isSameDay(
                              _selectedDate,
                              DateTime.now(),
                            ),
                          ),
                        ),
                      );
                      _refreshView();
                    },
                    child: const Text(
                      'Ver semana',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  WorkoutTemplateModel _combineTemplates(
    String planTemplateId,
    List<WorkoutTemplateModel> templates,
  ) {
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
    if (templates.length == 1) return primary;
    return WorkoutTemplateModel(
      id: planTemplateId,
      name: 'Plan actual',
      sportId: primary.sportId,
      sportIds: templates
          .expand(
            (template) => template.sportIds.isEmpty
                ? [template.sportId]
                : template.sportIds,
          )
          .toSet()
          .toList(),
      days: List.generate(7, (index) {
        final days = templates
            .expand((template) => template.days)
            .where((day) => day.weekday == index + 1);
        final typeIds = days
            .expand((day) => day.trainingTypeIds)
            .toSet()
            .toList();
        return WorkoutDayModel(
          id: '$planTemplateId-day-${index + 1}',
          name: names[index],
          weekday: index + 1,
          isRestDay: typeIds.isEmpty,
          trainingTypeIds: typeIds,
          exercises: days.expand((d) => d.exercises).toList(),
        );
      }),
    );
  }

  Future<void> _editActiveRoutine(WorkoutTemplateModel template) async {
    final repo = ref.read(trainingRepositoryProvider);
    final personal = repo
        .getRoutines()
        .where((r) => r.id == template.id)
        .firstOrNull;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => personal != null
            ? TemplateEditorScreen(initialRoutine: personal)
            : TemplateEditorScreen(initialTemplate: template),
      ),
    );
    if (!mounted) return;
    _refreshView();
  }

  WorkoutDayModel? _resolveDayForWeekday(
    WorkoutTemplateModel tpl,
    int weekday,
  ) {
    final day = tpl.days.where((d) => d.weekday == weekday).firstOrNull;
    if (day == null || day.isRestDay) return day;
    const weekdayNames = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    final lower = day.name.trim().toLowerCase();
    for (int i = 0; i < weekdayNames.length; i++) {
      if (i + 1 == weekday) continue;
      if (lower.startsWith('${weekdayNames[i]}:') ||
          lower.startsWith('${weekdayNames[i]} ')) {
        // Stale cached copy of another weekday duplicated onto this slot.
        return null;
      }
    }
    return day;
  }

  Future<void> _addRoutineToPlan(TrainingCyclePlan activePlan) async {
    final routine = await Navigator.push<WorkoutRoutineModel>(
      context,
      MaterialPageRoute(builder: (_) => const RoutineSelectorScreen()),
    );
    if (!mounted) return;
    if (routine != null) {
      await ref
          .read(periodizationServiceProvider)
          .addRoutine(activePlan, routine.toSessionTemplate());
      if (!mounted) return;
    }
    _refreshView();
  }

  Widget _buildMoreSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Herramientas',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.history, color: Colors.black54),
                  title: const Text(
                    'Historial y estadísticas',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const WorkoutsStatsScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.edit_note_rounded,
                    color: Colors.black54,
                  ),
                  title: const Text(
                    'Mis rutinas por deporte',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const RoutineSelectorScreen(manageMode: true),
                      ),
                    );
                    _refreshView();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.library_books_outlined,
                    color: Colors.black54,
                  ),
                  title: const Text(
                    'Editar plantillas',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TemplateMaintainerScreen(),
                      ),
                    );
                    _refreshView();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

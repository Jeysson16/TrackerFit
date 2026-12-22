import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/gemini_quick_chat_service.dart';
import '../../../../core/services/health_connect_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../ai_chat/presentation/widgets/quick_ai_chat_sheet.dart';
import '../../../home/presentation/widgets/module_header.dart';
import '../../../notifications/providers/notifications_provider.dart';
import '../../models/exercise_model.dart';
import '../../models/workout_day_model.dart';
import '../../models/workout_session_model.dart';
import '../../providers/workout_session_provider.dart';
import '../../repositories/training_repository.dart';
import '../widgets/exercise_evidence_sheet.dart';
import '../widgets/exercise_image.dart';
import 'exercise_picker_screen.dart';
import 'workout_complete_screen.dart';

bool isUnilateralExercise({
  String? exerciseName,
  String? prescription,
  ExerciseLogModel? log,
}) {
  if (log != null &&
      log.sets.any((s) => s.leftReps != null || s.rightReps != null)) {
    return true;
  }
  final name = (exerciseName ?? '').toLowerCase();
  final presc = (prescription ?? '').toLowerCase();
  const nameHints = [
    'unilateral',
    'a una pierna',
    'a un brazo',
    'una mano',
    'búlgara',
    'bulgara',
    'pistol',
    'zancada',
    'arquera',
    'single leg',
    'one arm',
    'c/l',
  ];
  if (nameHints.any(name.contains)) return true;
  const prescHints = ['c/l', 'por lado', 'por brazo', 'por pierna', 'cada lado'];
  return prescHints.any(presc.contains);
}

class WorkoutPlayerScreen extends ConsumerStatefulWidget {
  final String routineId;
  final String routineName;
  final WorkoutDayModel day;
  final List<ExerciseModel> exercisesDetails;
  final bool resumeActive;

  const WorkoutPlayerScreen({
    super.key,
    required this.routineId,
    required this.routineName,
    required this.day,
    required this.exercisesDetails,
    this.resumeActive = false,
  });

  @override
  ConsumerState<WorkoutPlayerScreen> createState() =>
      _WorkoutPlayerScreenState();
}

class _WorkoutPlayerScreenState extends ConsumerState<WorkoutPlayerScreen> {
  static const _bgCanvas = Color(0xFFF4F3FA);
  static const _heroDark = Color(0xFF19152B);
  static const _heroMid = Color(0xFF2E2450);
  static const _accentLavender = Color(0xFFCFC6FF);
  static const _accentPurple = Color(0xFF5B48B8);

  int? _activeSetIndex;
  String _activeField = ''; // 'kg', 'reps', 'left_reps', or 'right_reps'
  String? _input;
  final _previous = <String, List<SetLogModel>>{};
  final Map<String, bool> _unilateralOverrides = {};
  int _currentExerciseIndex = 0;
  bool _finishingWorkout = false;
  Timer? _elapsedTimer;
  Timer? _restTimer;
  int _restRemainingSeconds = 0;

  late final PageController _pageController = PageController(
    viewportFraction: 1.0,
  );
  late final _configs = [...widget.day.exercises];
  late final _details = {for (final e in widget.exercisesDetails) e.id: e};

  @override
  void initState() {
    super.initState();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final userId = ref.read(currentUserIdProvider);
      if (userId == null || userId.isEmpty) return;
      final history =
          ref
              .read(localStorageProvider)
              .getAllWorkouts()
              .where((w) => w.userId == userId && w.endTime != null)
              .toList()
            ..sort((a, b) => b.endTime!.compareTo(a.endTime!));
      for (final workout in history) {
        for (final e in workout.exercises) {
          final completed = e.sets.where((s) => s.isCompleted).toList();
          if (completed.isNotEmpty) {
            _previous.putIfAbsent(e.exerciseId, () => completed);
          }
        }
      }
      if (!widget.resumeActive) {
        ref
            .read(workoutSessionProvider.notifier)
            .startWorkout(
              widget.routineId,
              widget.day.id,
              widget.routineName,
              userId,
              widget.day.exercises,
              day: widget.day,
            );
      } else {
        final existing = ref.read(workoutSessionProvider);
        if (existing != null && existing.exercises.length != _configs.length) {
          setState(() {
            _configs
              ..clear()
              ..addAll(
                existing.exercises.map((ex) {
                  final match = widget.day.exercises
                      .where((c) => c.exerciseId == ex.exerciseId)
                      .firstOrNull;
                  return match ??
                      ExerciseConfigModel(exerciseId: ex.exerciseId);
                }),
              );
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startRestTimer([int seconds = 90]) {
    _restTimer?.cancel();
    setState(() => _restRemainingSeconds = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_restRemainingSeconds <= 1) {
        timer.cancel();
        setState(() => _restRemainingSeconds = 0);
      } else {
        setState(() => _restRemainingSeconds--);
      }
    });
  }

  void _stopRestTimer() {
    _restTimer?.cancel();
    setState(() => _restRemainingSeconds = 0);
  }

  String _formatClock(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String _elapsed(DateTime start) {
    final seconds = DateTime.now().difference(start).inSeconds.clamp(0, 999999);
    final h = seconds ~/ 3600;
    final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  void _goToExercise(int index) {
    if (index == _currentExerciseIndex) return;
    setState(() {
      _currentExerciseIndex = index;
      _activeSetIndex = null;
      _input = null;
    });
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(workoutSessionProvider);
    if (session == null) {
      return const Scaffold(
        backgroundColor: _bgCanvas,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (session.exercises.isEmpty ||
        _currentExerciseIndex >= session.exercises.length) {
      return const Scaffold(
        backgroundColor: _bgCanvas,
        body: Center(child: Text('No hay ejercicios configurados.')),
      );
    }

    final currentExerciseLog = session.exercises[_currentExerciseIndex];
    final currentExerciseDetail = _details[currentExerciseLog.exerciseId];
    final activeVariation = currentExerciseLog.notes?.trim();
    final effectiveExercise = currentExerciseDetail == null
        ? null
        : (activeVariation != null && activeVariation.isNotEmpty)
        ? currentExerciseDetail.copyWith(
            name: '${currentExerciseDetail.name} · $activeVariation',
          )
        : currentExerciseDetail;
    final prescription = _currentExerciseIndex < _configs.length
        ? _configs[_currentExerciseIndex].prescription
        : null;

    final totalSessionSets = session.exercises.fold<int>(
      0,
      (sum, ex) => sum + ex.sets.length,
    );
    final completedSessionSets = session.exercises.fold<int>(
      0,
      (sum, ex) => sum + ex.sets.where((s) => s.isCompleted).length,
    );
    final sessionProgress = totalSessionSets == 0
        ? 0.0
        : (completedSessionSets / totalSessionSets).clamp(0.0, 1.0);
    final currentExerciseDone =
        currentExerciseLog.sets.isNotEmpty &&
        currentExerciseLog.sets.every((s) => s.isCompleted);
    final hasNextExercise =
        _currentExerciseIndex < session.exercises.length - 1;
    final nextExerciseName = hasNextExercise
        ? (_details[session.exercises[_currentExerciseIndex + 1].exerciseId]
                  ?.name ??
              'Siguiente ejercicio')
        : null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleExitRequest(session);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _bgCanvas,
          body: Column(
            children: [
              _buildHeroHeader(
                session: session,
                effectiveExercise: effectiveExercise,
                prescription: prescription,
                completedSets: completedSessionSets,
                totalSets: totalSessionSets,
                progress: sessionProgress,
              ),
              Expanded(
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pageController,
                      physics: const BouncingScrollPhysics(),
                      itemCount: session.exercises.length,
                      onPageChanged: (index) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _currentExerciseIndex = index;
                          _activeSetIndex = null;
                          _input = null;
                        });
                      },
                      itemBuilder: (context, index) {
                        final exLog = session.exercises[index];
                        final exDetail = _details[exLog.exerciseId];
                        final exVariation = exLog.notes?.trim();
                        final exEffective = exDetail == null
                            ? null
                            : (exVariation != null && exVariation.isNotEmpty)
                            ? exDetail.copyWith(
                                name: '${exDetail.name} · $exVariation',
                              )
                            : exDetail;
                        final exPrescription = index < _configs.length
                            ? _configs[index].prescription
                            : null;
                        final exUnilateral = _isUnilateral(
                          exLog,
                          exDetail,
                          exPrescription,
                        );

                        return AnimatedBuilder(
                          animation: _pageController,
                          builder: (context, child) {
                            double delta = 0;
                            if (_pageController.hasClients &&
                                _pageController.position.hasContentDimensions) {
                              final page =
                                  _pageController.page ??
                                  _currentExerciseIndex.toDouble();
                              delta = (page - index).abs().clamp(0.0, 1.0);
                            }
                            final scale = 1.0 - (delta * 0.05);
                            final opacity = (1.0 - (delta * 0.28)).clamp(
                              0.72,
                              1.0,
                            );
                            return Transform.scale(
                              scale: scale,
                              child: Opacity(opacity: opacity, child: child),
                            );
                          },
                          child: SingleChildScrollView(
                            key: PageStorageKey('ex_page_${exLog.id}'),
                            padding: EdgeInsets.fromLTRB(
                              16,
                              14,
                              16,
                              _activeSetIndex != null ? 24 : 104,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildExerciseSpotlightCard(
                                  session: session,
                                  exerciseIndex: index,
                                  log: exLog,
                                  detail: exDetail,
                                  effectiveExercise: exEffective,
                                  activeVariation: exVariation,
                                  prescription: exPrescription,
                                ),
                                const SizedBox(height: 14),
                                _buildSetsCard(
                                  exLog,
                                  isBodyweight:
                                      exDetail?.sportId == 'sport_calisthenics',
                                  isUnilateral: exUnilateral,
                                  onToggleUnilateral: () {
                                    final key = exLog.id ?? exLog.exerciseId;
                                    setState(() {
                                      _unilateralOverrides[key] = !exUnilateral;
                                      if (_activeField == 'left_reps' ||
                                          _activeField == 'right_reps') {
                                        _activeField = 'reps';
                                        _input = null;
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    if (_activeSetIndex == null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: SafeArea(
                          top: false,
                          child: _buildFloatingSwipeDock(
                            session: session,
                            hasNext: hasNextExercise,
                            nextName: nextExerciseName,
                            currentDone: currentExerciseDone,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_activeSetIndex != null)
                _buildCustomKeyboard(
                  currentExerciseLog,
                  isBodyweight:
                      currentExerciseDetail?.sportId == 'sport_calisthenics',
                  isUnilateral: _isUnilateral(
                    currentExerciseLog,
                    currentExerciseDetail,
                    prescription,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroHeader({
    required WorkoutSessionModel session,
    required ExerciseModel? effectiveExercise,
    required String? prescription,
    required int completedSets,
    required int totalSets,
    required double progress,
  }) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_heroDark, _heroMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x3319152B),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -30,
            top: -10,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 0.06,
                  child: ModuleMark(training: true, size: 120),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _glassIconButton(
                        tooltip: 'Pausar o salir',
                        icon: Icons.arrow_back_rounded,
                        onTap: () => _handleExitRequest(session),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF4ADE80),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _elapsed(session.startTime),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    '$completedSets/$totalSets series',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.routineName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.62),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _glassIconButton(
                        tooltip: 'Chat IA',
                        icon: Icons.auto_awesome_rounded,
                        iconColor: _accentLavender,
                        onTap: () => showQuickAiChatSheet(
                          context,
                          initialMode: QuickAiMode.workout,
                          activeSession: session,
                          exerciseName: effectiveExercise?.name ?? 'Ejercicio',
                          prescription: prescription,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _accentLavender,
                          foregroundColor: _heroDark,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          minimumSize: const Size(0, 40),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        onPressed: _finishingWorkout ? null : _finishWorkout,
                        child: Text(_finishingWorkout ? '...' : 'Finalizar'),
                      ),
                    ],
                  ),
                  if (_restRemainingSeconds > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3E3269),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _accentLavender.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.hourglass_top_rounded,
                            color: _accentLavender,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Descanso ${_formatClock(_restRemainingSeconds)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _restRemainingSeconds += 30),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                '+30s',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _stopRestTimer,
                            child: const Text(
                              'Saltar',
                              style: TextStyle(
                                color: _accentLavender,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassIconButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: iconColor, size: 20),
          ),
        ),
      ),
    );
  }

  Future<void> _showExerciseListSheet(WorkoutSessionModel session) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ejercicios de la sesión',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _addToSession();
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Añadir'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: session.exercises.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final log = session.exercises[index];
                    final detail = _details[log.exerciseId];
                    final doneCount = log.sets
                        .where((s) => s.isCompleted)
                        .length;
                    final allDone =
                        log.sets.isNotEmpty && doneCount == log.sets.length;
                    final isCurrent = index == _currentExerciseIndex;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      selected: isCurrent,
                      selectedTileColor: const Color(0xFFF3F0FF),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: allDone
                            ? const Color(0xFFDCFCE7)
                            : isCurrent
                            ? _heroDark
                            : const Color(0xFFF4F3FA),
                        child: allDone
                            ? const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Color(0xFF15803D),
                              )
                            : Text(
                                '${index + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isCurrent ? Colors.white : _heroDark,
                                ),
                              ),
                      ),
                      title: Text(
                        detail?.name ?? 'Ejercicio ${index + 1}',
                        style: TextStyle(
                          fontWeight: isCurrent
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '$doneCount/${log.sets.length} series${log.notes != null && log.notes!.isNotEmpty ? ' · ${log.notes}' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      trailing: isCurrent
                          ? const Icon(
                              Icons.play_arrow_rounded,
                              color: _accentPurple,
                            )
                          : const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.grey,
                            ),
                      onTap: () {
                        Navigator.pop(context);
                        _goToExercise(index);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExerciseSpotlightCard({
    Key? key,
    required WorkoutSessionModel session,
    required int exerciseIndex,
    required ExerciseLogModel log,
    required ExerciseModel? detail,
    required ExerciseModel? effectiveExercise,
    required String? activeVariation,
    required String? prescription,
  }) {
    return Container(
      key: key,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE7E4F3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF19152B).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _showExerciseListSheet(session),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDE9FE),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ejercicio ${exerciseIndex + 1} de ${session.exercises.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _accentPurple,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: _accentPurple,
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              if (prescription != null && prescription.isNotEmpty)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F3FA),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      prescription,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF40385D),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            detail?.name ?? 'Ejercicio personalizado',
            style: const TextStyle(
              fontSize: 22,
              height: 1.15,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              color: _heroDark,
            ),
          ),
          if (activeVariation != null && activeVariation.isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => _showVariationSheet(log, detail),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.swap_horiz_rounded,
                      size: 15,
                      color: _accentPurple,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Variación: $activeVariation',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _accentPurple,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          ...() {
            final notifier = ref.read(workoutSessionProvider.notifier);
            final group = notifier.supersetGroupFor(log.id!);
            final members = notifier.supersetMemberIndices(log.id!);
            if (group == null || members.length < 2) return const <Widget>[];
            final partnerIdx = members.firstWhere(
              (i) => i != exerciseIndex,
              orElse: () => exerciseIndex,
            );
            final partnerName =
                _details[session.exercises[partnerIdx].exerciseId]?.name ??
                'Ejercicio ${partnerIdx + 1}';
            final label = members.length == 2
                ? 'Biserie $group'
                : 'Serie compuesta $group';
            return [
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _goToExercise(partnerIdx),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBAE6FD)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.link_rounded,
                        size: 15,
                        color: Color(0xFF0369A1),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '$label · Ir a $partnerName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0369A1),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: Color(0xFF0369A1),
                      ),
                    ],
                  ),
                ),
              ),
            ];
          }(),
          if (effectiveExercise != null) ...[
            const SizedBox(height: 14),
            Container(
              height: 192,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFECEAF5)),
              ),
              child: ExerciseImage(
                effectiveExercise,
                caption: true,
                showYoutubeAction: true,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _cardToolButton(
                  icon: Icons.whatshot_outlined,
                  label: 'Calentar',
                  tint: const Color(0xFFFFF7ED),
                  color: const Color(0xFFC2410C),
                  onTap: () {
                    ref
                        .read(workoutSessionProvider.notifier)
                        .addSetToExercise(log.id!, isWarmup: true);
                    if (_activeSetIndex != null) {
                      setState(() => _activeSetIndex = _activeSetIndex! + 1);
                    }
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _cardToolButton(
                  icon: Icons.swap_horiz_rounded,
                  label: activeVariation != null && activeVariation.isNotEmpty
                      ? 'Var. ✓'
                      : 'Variación',
                  tint: const Color(0xFFF3F0FF),
                  color: _accentPurple,
                  onTap: () => _showVariationSheet(log, detail),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _cardToolButton(
                  icon: Icons.link_rounded,
                  label:
                      ref
                              .read(workoutSessionProvider.notifier)
                              .supersetGroupFor(log.id!) !=
                          null
                      ? 'Bis. ${ref.read(workoutSessionProvider.notifier).supersetGroupFor(log.id!)}'
                      : 'Biserie',
                  tint: const Color(0xFFE0F2FE),
                  color: const Color(0xFF0369A1),
                  onTap: () => _showSupersetSheet(session, exerciseIndex, log),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _cardToolButton(
                  icon: Icons.videocam_outlined,
                  label: 'Evidencia',
                  tint: const Color(0xFFECFDF5),
                  color: const Color(0xFF15803D),
                  onTap: () => _openEvidenceForExercise(
                    session: session,
                    log: log,
                    exerciseName: detail?.name ?? 'Ejercicio',
                    variation: activeVariation,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cardToolButton({
    required IconData icon,
    required String label,
    required Color tint,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: tint,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isUnilateral(
    ExerciseLogModel log,
    ExerciseModel? detail,
    String? prescription,
  ) {
    final key = log.id ?? log.exerciseId;
    if (_unilateralOverrides.containsKey(key)) {
      return _unilateralOverrides[key]!;
    }
    return isUnilateralExercise(
      exerciseName: detail?.name,
      prescription: prescription,
      log: log,
    );
  }

  SetLogModel _finalizeUnilateralSet(SetLogModel set, bool isUnilateral) {
    if (!isUnilateral) return set;
    final left = set.leftReps ?? set.rightReps ?? set.reps;
    final right = set.rightReps ?? set.leftReps ?? set.reps;
    final avg = (left != null && right != null)
        ? ((left + right) / 2).round()
        : (left ?? right ?? set.reps);
    return set.copyWith(leftReps: left, rightReps: right, reps: avg);
  }

  Widget _buildSetsCard(
    ExerciseLogModel currentExerciseLog, {
    bool isBodyweight = false,
    bool isUnilateral = false,
    VoidCallback? onToggleUnilateral,
  }) {
    final completedInExercise = currentExerciseLog.sets
        .where((s) => s.isCompleted)
        .length;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE7E4F3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF19152B).withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Flexible(
                child: Text(
                  'Series',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: _heroDark,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: completedInExercise == currentExerciseLog.sets.length
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFF4F3FA),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$completedInExercise/${currentExerciseLog.sets.length}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: completedInExercise == currentExerciseLog.sets.length
                        ? const Color(0xFF15803D)
                        : _accentPurple,
                  ),
                ),
              ),
              const Spacer(),
              if (onToggleUnilateral != null) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onToggleUnilateral,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isUnilateral
                          ? const Color(0xFFEDE9FE)
                          : const Color(0xFFF4F3FA),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isUnilateral
                            ? _accentPurple
                            : const Color(0xFFE2E0EE),
                      ),
                    ),
                    child: Text(
                      'Izq/Der',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isUnilateral
                            ? _accentPurple
                            : const Color(0xFF6E6885),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _startRestTimer(90),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F3FA),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: 14,
                        color: _accentPurple,
                      ),
                      SizedBox(width: 3),
                      Text(
                        '90s',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _accentPurple,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                const SizedBox(
                  width: 34,
                  child: Text(
                    'SET',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      color: Color(0xFF7B7690),
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    isUnilateral ? 'ANT.' : 'ANTERIOR',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      color: Color(0xFF7B7690),
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                SizedBox(
                  width: isUnilateral ? 52 : 64,
                  child: Text(
                    isBodyweight ? '+KG' : 'KG',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      color: Color(0xFF7B7690),
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                SizedBox(width: isUnilateral ? 6 : 8),
                if (isUnilateral) ...[
                  const SizedBox(
                    width: 46,
                    child: Text(
                      'IZQ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        color: Color(0xFF5B48B8),
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const SizedBox(
                    width: 46,
                    child: Text(
                      'DER',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        color: Color(0xFF5B48B8),
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ] else
                  const SizedBox(
                    width: 64,
                    child: Text(
                      'REPS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        color: Color(0xFF7B7690),
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                SizedBox(width: isUnilateral ? 42 : 44),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ...currentExerciseLog.sets.asMap().entries.map((entry) {
            final index = entry.key;
            final setInfo = entry.value;
            final previous = _previous[currentExerciseLog.exerciseId]
                ?.where((s) => s.setOrder == setInfo.setOrder)
                .firstOrNull;
            final isWeightActive =
                _activeSetIndex == index && _activeField == 'kg';
            final isRepActive =
                _activeSetIndex == index && _activeField == 'reps';
            final isLeftRepActive =
                _activeSetIndex == index && _activeField == 'left_reps';
            final isRightRepActive =
                _activeSetIndex == index && _activeField == 'right_reps';
            final isRowActive = _activeSetIndex == index;

            String setLabel = '${setInfo.setOrder}';
            if (setInfo.isWarmup) setLabel = 'W';
            if (setInfo.isDropSet) setLabel = 'D';
            final setVariation = ref
                .read(workoutSessionProvider.notifier)
                .variationForSet(currentExerciseLog.id!, index);

            final rowBg = isRowActive
                ? const Color(0xFFF3F0FF)
                : setInfo.isCompleted
                ? const Color(0xFFECFDF5)
                : setInfo.isWarmup
                ? const Color(0xFFFFFBEB)
                : const Color(0xFFF9F8FC);

            final rowBorder = isRowActive
                ? const Color(0xFF7C3AED)
                : setInfo.isCompleted
                ? const Color(0xFFA7F3D0)
                : setInfo.isWarmup
                ? const Color(0xFFFDE68A)
                : Colors.transparent;

            final rowWidget = AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: rowBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: rowBorder,
                  width: isRowActive ? 1.5 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => _pickVariationForSet(
                          currentExerciseLog,
                          index,
                          currentVariation: setVariation,
                          canDelete: currentExerciseLog.sets.length > 1,
                        ),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: setInfo.isWarmup
                                ? const Color(0xFFFEF3C7)
                                : setInfo.isDropSet
                                ? const Color(0xFFFCE7F3)
                                : setVariation != null
                                ? const Color(0xFFEDE9FE)
                                : Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: setInfo.isWarmup
                                  ? const Color(0xFFF59E0B)
                                  : setVariation != null
                                  ? _accentPurple
                                  : const Color(0xFFE2E0EE),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              setLabel,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: setInfo.isWarmup
                                    ? const Color(0xFFB45309)
                                    : setInfo.isDropSet
                                    ? const Color(0xFFBE185D)
                                    : setVariation != null
                                    ? _accentPurple
                                    : _heroDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          previous == null
                              ? '—'
                              : [
                                  if (previous.weightKg != null &&
                                      previous.weightKg! > 0)
                                    '${previous.weightKg}kg',
                                  if (previous.leftReps != null ||
                                      previous.rightReps != null)
                                    '${previous.leftReps ?? previous.reps ?? '—'}I/${previous.rightReps ?? previous.reps ?? '—'}D'
                                  else if (previous.reps != null)
                                    isUnilateral
                                        ? '${previous.reps}c/l'
                                        : '${previous.reps} reps',
                                ].join('×'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: isUnilateral ? 11 : 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _input = null;
                            _activeSetIndex = index;
                            _activeField = 'kg';
                          });
                        },
                        child: Container(
                          width: isUnilateral ? 52 : 64,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isWeightActive
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.85),
                            border: Border.all(
                              color: isWeightActive
                                  ? _accentPurple
                                  : const Color(0xFFE2E0EE),
                              width: isWeightActive ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              (isWeightActive ? _input : null) ??
                                  (setInfo.weightKg != null &&
                                          setInfo.weightKg! > 0
                                      ? (isBodyweight
                                            ? '+${setInfo.weightKg!.toStringAsFixed(setInfo.weightKg! % 1 == 0 ? 0 : 1)}'
                                            : setInfo.weightKg!.toString())
                                      : (isBodyweight ? 'PC' : '—')),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize:
                                    isBodyweight &&
                                        (setInfo.weightKg == null ||
                                            setInfo.weightKg == 0) &&
                                        !isWeightActive
                                    ? 12
                                    : 15,
                                color:
                                    setInfo.weightKg == null ||
                                        setInfo.weightKg == 0
                                    ? const Color(0xFF7B7690)
                                    : _heroDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: isUnilateral ? 6 : 8),
                      if (isUnilateral) ...[
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _input = null;
                              _activeSetIndex = index;
                              _activeField = 'left_reps';
                            });
                          },
                          child: Container(
                            width: 46,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isLeftRepActive
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.85),
                              border: Border.all(
                                color: isLeftRepActive
                                    ? _accentPurple
                                    : const Color(0xFFE2E0EE),
                                width: isLeftRepActive ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                (isLeftRepActive ? _input : null) ??
                                    setInfo.leftReps?.toString() ??
                                    setInfo.reps?.toString() ??
                                    '—',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: setInfo.leftReps == null
                                      ? const Color(0xFF7B7690)
                                      : _heroDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _input = null;
                              _activeSetIndex = index;
                              _activeField = 'right_reps';
                            });
                          },
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 46,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: isRightRepActive
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.85),
                                  border: Border.all(
                                    color: isRightRepActive
                                        ? _accentPurple
                                        : const Color(0xFFE2E0EE),
                                    width: isRightRepActive ? 2 : 1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    (isRightRepActive ? _input : null) ??
                                        setInfo.rightReps?.toString() ??
                                        setInfo.reps?.toString() ??
                                        '—',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: setInfo.rightReps == null
                                          ? const Color(0xFF7B7690)
                                          : _heroDark,
                                    ),
                                  ),
                                ),
                              ),
                              if (setInfo.rir != null)
                                Positioned(
                                  right: -5,
                                  top: -5,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: _rirColor(setInfo.rir!),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${setInfo.rir}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ] else
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _input = null;
                              _activeSetIndex = index;
                              _activeField = 'reps';
                            });
                          },
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 64,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: isRepActive
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.85),
                                  border: Border.all(
                                    color: isRepActive
                                        ? _accentPurple
                                        : const Color(0xFFE2E0EE),
                                    width: isRepActive ? 2 : 1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    (isRepActive ? _input : null) ??
                                        setInfo.reps?.toString() ??
                                        '—',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: setInfo.reps == null
                                          ? const Color(0xFF7B7690)
                                          : _heroDark,
                                    ),
                                  ),
                                ),
                              ),
                              if (setInfo.rir != null)
                                Positioned(
                                  right: -5,
                                  top: -5,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: _rirColor(setInfo.rir!),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${setInfo.rir}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      SizedBox(width: isUnilateral ? 8 : 10),
                      GestureDetector(
                        onTap: () {
                          final newValue = !setInfo.isCompleted;
                          final updated = newValue
                              ? _finalizeUnilateralSet(
                                  setInfo,
                                  isUnilateral,
                                ).copyWith(isCompleted: true)
                              : setInfo.copyWith(isCompleted: false);
                          ref
                              .read(workoutSessionProvider.notifier)
                              .updateSetLog(
                                currentExerciseLog.id!,
                                index,
                                updated,
                              );
                          if (newValue) {
                            _startRestTimer(90);
                            if (setInfo.rir == null) {
                              setState(() {
                                _input = null;
                                _activeSetIndex = index;
                                _activeField = isUnilateral
                                    ? 'left_reps'
                                    : 'reps';
                              });
                            }
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: setInfo.isCompleted
                                ? const Color(0xFF16A34A)
                                : Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: setInfo.isCompleted
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFD4D0E5),
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 19,
                            color: setInfo.isCompleted
                                ? Colors.white
                                : const Color(0xFFB5B0C8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (setVariation != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 38, top: 6),
                      child: GestureDetector(
                        onTap: () => _pickVariationForSet(
                          currentExerciseLog,
                          index,
                          currentVariation: setVariation,
                          canDelete: currentExerciseLog.sets.length > 1,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDE9FE),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Variación: $setVariation',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _accentPurple,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );

            if (currentExerciseLog.sets.length <= 1) return rowWidget;

            return GestureDetector(
              onLongPress: () => _pickVariationForSet(
                currentExerciseLog,
                index,
                currentVariation: setVariation,
                canDelete: true,
              ),
              child: rowWidget,
            );
          }),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF3F0FF),
                    foregroundColor: _accentPurple,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    ref
                        .read(workoutSessionProvider.notifier)
                        .addSetToExercise(currentExerciseLog.id!);
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'Agregar serie',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _heroDark,
                    side: const BorderSide(color: Color(0xFFDCD8EC)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _addSetWithVariation(currentExerciseLog),
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: const Text(
                    'Con variación',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingSwipeDock({
    required WorkoutSessionModel session,
    required bool hasNext,
    required String? nextName,
    required bool currentDone,
  }) {
    final canPrev = _currentExerciseIndex > 0;
    final currentLog = session.exercises[_currentExerciseIndex];
    final doneSets = currentLog.sets.where((s) => s.isCompleted).length;
    final totalSets = currentLog.sets.length;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: currentDone
            ? (hasNext ? _accentPurple : const Color(0xFF10B981))
            : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: currentDone ? Colors.transparent : const Color(0xFFE2DFF0),
        ),
        boxShadow: [
          BoxShadow(
            color: (currentDone ? _accentPurple : const Color(0xFF19152B))
                .withValues(alpha: currentDone ? 0.28 : 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Ejercicio anterior',
            onPressed: canPrev
                ? () => _goToExercise(_currentExerciseIndex - 1)
                : null,
            icon: Icon(
              Icons.chevron_left_rounded,
              color: !canPrev
                  ? Colors.transparent
                  : currentDone
                  ? Colors.white70
                  : _heroDark,
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (currentDone) {
                  if (hasNext) {
                    _goToExercise(_currentExerciseIndex + 1);
                  } else if (!_finishingWorkout) {
                    _finishWorkout();
                  }
                } else {
                  _showExerciseListSheet(session);
                }
              },
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: currentDone
                    ? Row(
                        key: ValueKey('done_$hasNext'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: hasNext
                                ? const Color(0xFF86EFAC)
                                : Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              hasNext
                                  ? 'Siguiente: ${nextName ?? ''}'
                                  : (_finishingWorkout
                                        ? 'Guardando...'
                                        : 'Finalizar sesión'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        key: ValueKey('swipe_$_currentExerciseIndex'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < session.exercises.length; i++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2.5,
                                  ),
                                  width: i == _currentExerciseIndex ? 16 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color:
                                        session.exercises[i].sets.isNotEmpty &&
                                            session.exercises[i].sets.every(
                                              (s) => s.isCompleted,
                                            )
                                        ? const Color(0xFF16A34A)
                                        : i == _currentExerciseIndex
                                        ? _heroDark
                                        : const Color(0xFFD5D1E6),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Desliza para cambiar · $doneSets/$totalSets series',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF6E6885),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          IconButton(
            tooltip: hasNext ? 'Siguiente ejercicio' : 'Finalizar',
            onPressed: hasNext
                ? () => _goToExercise(_currentExerciseIndex + 1)
                : (_finishingWorkout ? null : _finishWorkout),
            icon: Icon(
              hasNext ? Icons.chevron_right_rounded : Icons.check_rounded,
              color: currentDone ? Colors.white : _heroDark,
            ),
          ),
        ],
      ),
    );
  }

  Color _rirColor(int rir) {
    if (rir <= 0) return const Color(0xFFDC2626);
    if (rir == 1) return const Color(0xFFEF4444);
    if (rir == 2) return const Color(0xFFF97316);
    if (rir == 3) return const Color(0xFFF59E0B);
    if (rir <= 5) return const Color(0xFF16A34A);
    return const Color(0xFF2563EB);
  }

  Widget _buildCustomKeyboard(
    ExerciseLogModel currentExerciseLog, {
    required bool isBodyweight,
    bool isUnilateral = false,
  }) {
    final activeSet =
        _activeSetIndex != null &&
            _activeSetIndex! < currentExerciseLog.sets.length
        ? currentExerciseLog.sets[_activeSetIndex!]
        : null;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFECEAF4),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 14,
            offset: Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _heroDark,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'RIR',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                for (final r in [0, 1, 2, 3, 4, 5, 6])
                  _buildRirCircle(
                    r,
                    _rirColor(r),
                    currentExerciseLog,
                    selected: activeSet?.rir == r,
                  ),
                _buildRirCircle(
                  '✕',
                  const Color(0xFF64748B),
                  currentExerciseLog,
                  selected: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildKey('1', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(child: _buildKey('2', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(child: _buildKey('3', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(
                child: _buildActionKey(
                  icon: Icons.keyboard_arrow_down_rounded,
                  onTap: () => setState(() => _activeSetIndex = null),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildKey('4', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(child: _buildKey('5', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(child: _buildKey('6', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(
                child: _buildActionKey(
                  icon: Icons.backspace_outlined,
                  onTap: () => _editNumber(currentExerciseLog, 'backspace'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildKey('7', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(child: _buildKey('8', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(child: _buildKey('9', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTextActionKey(
                  label: activeSet?.isDropSet == true ? 'Drop ✓' : 'Drop',
                  active: activeSet?.isDropSet == true,
                  onTap: () {
                    if (_activeSetIndex == null || activeSet == null) return;
                    _showDropSetSheet(currentExerciseLog, _activeSetIndex!);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildKey('.', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(child: _buildKey('0', currentExerciseLog)),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTextActionKey(
                  label: isBodyweight ? 'PC' : '0 kg',
                  active:
                      _activeField == 'kg' &&
                      (activeSet?.weightKg == null || activeSet?.weightKg == 0),
                  onTap: () {
                    if (_activeSetIndex == null || activeSet == null) return;
                    setState(() => _input = null);
                    ref
                        .read(workoutSessionProvider.notifier)
                        .updateSetLog(
                          currentExerciseLog.id!,
                          _activeSetIndex!,
                          activeSet.copyWith(weightKg: null),
                        );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_activeSetIndex == null || activeSet == null) return;
                    ref
                        .read(workoutSessionProvider.notifier)
                        .updateSetLog(
                          currentExerciseLog.id!,
                          _activeSetIndex!,
                          _finalizeUnilateralSet(
                            activeSet,
                            isUnilateral,
                          ).copyWith(isCompleted: true),
                        );
                    _startRestTimer(90);
                    setState(() {
                      if (_activeSetIndex! <
                          currentExerciseLog.sets.length - 1) {
                        _input = null;
                        _activeSetIndex = _activeSetIndex! + 1;
                      } else {
                        _activeSetIndex = null;
                      }
                    });
                  },
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _editNumber(ExerciseLogModel exercise, String key) {
    final index = _activeSetIndex;
    if (index == null) return;
    final set = exercise.sets[index];
    final weight = _activeField == 'kg';
    final isLeft = _activeField == 'left_reps';
    final isRight = _activeField == 'right_reps';
    var value = _input ?? '';
    if (key == 'backspace') {
      value =
          _input ??
          (weight
              ? set.weightKg?.toString().replaceFirst(RegExp(r'\.0$'), '')
              : isLeft
              ? (set.leftReps ?? set.reps)?.toString()
              : isRight
              ? (set.rightReps ?? set.reps)?.toString()
              : set.reps?.toString()) ??
          '';
      if (value.isNotEmpty) value = value.substring(0, value.length - 1);
    } else {
      if (key == '.' && (!weight || value.contains('.'))) return;
      value += key;
      if (value == '.') value = '0.';
    }
    setState(() => _input = value);
    final SetLogModel updated;
    if (weight) {
      updated = set.copyWith(weightKg: double.tryParse(value));
    } else if (isLeft) {
      final parsedLeft = int.tryParse(value);
      final rightVal = set.rightReps;
      final syncedReps = (parsedLeft != null && rightVal != null)
          ? ((parsedLeft + rightVal) / 2).round()
          : (parsedLeft ?? rightVal);
      updated = set.copyWith(leftReps: parsedLeft, reps: syncedReps);
    } else if (isRight) {
      final parsedRight = int.tryParse(value);
      final leftVal = set.leftReps;
      final syncedReps = (leftVal != null && parsedRight != null)
          ? ((leftVal + parsedRight) / 2).round()
          : (parsedRight ?? leftVal);
      updated = set.copyWith(rightReps: parsedRight, reps: syncedReps);
    } else {
      updated = set.copyWith(reps: int.tryParse(value));
    }
    ref
        .read(workoutSessionProvider.notifier)
        .updateSetLog(exercise.id!, index, updated);
  }

  Widget _buildKey(String label, ExerciseLogModel currentExerciseLog) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _editNumber(currentExerciseLog, label),
        child: SizedBox(
          height: 46,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: _heroDark,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionKey({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFDDD9EB),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Center(child: Icon(icon, color: _heroDark, size: 22)),
        ),
      ),
    );
  }

  Widget _buildTextActionKey({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Material(
      color: active ? _heroDark : const Color(0xFFDDD9EB),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : _heroDark,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRirCircle(
    dynamic value,
    Color color,
    ExerciseLogModel currentExerciseLog, {
    required bool selected,
  }) {
    return GestureDetector(
      onTap: () {
        if (_activeSetIndex != null) {
          final setLog = currentExerciseLog.sets[_activeSetIndex!];
          final parsedRir = value is int ? value : null;
          ref
              .read(workoutSessionProvider.notifier)
              .updateSetLog(
                currentExerciseLog.id!,
                _activeSetIndex!,
                setLog.copyWith(rir: parsedRir),
              );
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected ? Border.all(color: _heroDark, width: 2.5) : null,
        ),
        child: Center(
          child: Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleExitRequest(WorkoutSessionModel session) async {
    final totalSets = session.exercises.fold<int>(
      0,
      (sum, ex) => sum + ex.sets.length,
    );
    final completedSets = session.exercises.fold<int>(
      0,
      (sum, ex) => sum + ex.sets.where((s) => s.isCompleted).length,
    );

    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          '¿Salir del entrenamiento?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Llevas $completedSets de $totalSets series completadas. Elige qué hacer con esta sesión:',
              style: TextStyle(color: Colors.grey.shade700, height: 1.35),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFEDE9FE),
                child: Icon(Icons.play_circle_outline, color: _accentPurple),
              ),
              title: const Text(
                'Seguir en segundo plano',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'El cronómetro sigue corriendo y vuelves desde Entrenamiento.',
              ),
              onTap: () => Navigator.pop(context, 'background'),
            ),
            const Divider(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE0F2FE),
                child: Icon(
                  Icons.bookmark_added_outlined,
                  color: Color(0xFF0369A1),
                ),
              ),
              title: const Text(
                'Guardar para continuar después',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Pausa y guarda para seguir en el mismo tramo o hacer lo pendiente a otra hora/día.',
              ),
              onTap: () => Navigator.pop(context, 'save_pause'),
            ),
            const Divider(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFEE2E2),
                child: Icon(Icons.delete_outline, color: Color(0xFFB91C1C)),
              ),
              title: const Text(
                'Salir sin guardar',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB91C1C),
                ),
              ),
              subtitle: const Text(
                'Descarta esta sesión y todo lo registrado.',
              ),
              onTap: () => Navigator.pop(context, 'discard'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Seguir entrenando'),
          ),
        ],
      ),
    );

    if (action == null || !mounted) return;
    if (action == 'background') {
      Navigator.pop(context);
      return;
    }
    if (action == 'save_pause') {
      await ref
          .read(workoutSessionProvider.notifier)
          .saveAndPauseWorkout(
            day: widget.day,
            routineName: widget.routineName,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Entrenamiento guardado. Podrás continuarlo desde Entrenamiento.',
          ),
        ),
      );
      Navigator.pop(context);
      return;
    }
    if (action == 'discard') {
      ref.read(workoutSessionProvider.notifier).discardWorkout();
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _finishWorkout() async {
    setState(() => _finishingWorkout = true);

    final activeSession = ref.read(workoutSessionProvider);
    final completion = await ref
        .read(workoutSessionProvider.notifier)
        .endWorkout();

    if (completion != null && activeSession != null) {
      await HealthConnectService().saveWorkout(
        start: activeSession.startTime,
        end: DateTime.now(),
        title: activeSession.name ?? 'Entrenamiento TrackerFit',
      );
      final notifState = ref.read(notificationsProvider);
      await ref
          .read(notificationsProvider.notifier)
          .addNotification(
            title: 'Sesión completada',
            body:
                'Terminaste ${activeSession.name ?? 'tu entrenamiento'} (${completion.summary.completedSets} series · ${completion.summary.totalVolume.round()} kg).',
            category: 'training',
            triggerLocal: notifState.workoutAlertsEnabled,
          );
    }

    if (!mounted) return;
    setState(() => _finishingWorkout = false);
    if (completion == null) return;

    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutCompleteScreen(result: completion),
      ),
    );
  }

  Future<void> _showVariationSheet(
    ExerciseLogModel log,
    ExerciseModel? detail,
  ) async {
    const presets = [
      'Con mochila',
      'Con banda de resistencia',
      'Con liga asistida',
      'Con lastre',
      'Unilateral',
      'Pies elevados',
      'Tempo lento',
      'En anillas / paralelas',
      'Sin equipo',
    ];
    final controller = TextEditingController(text: log.notes ?? '');
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.viewInsetsOf(context).bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Variación para ${detail?.name ?? 'este ejercicio'}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Elige un equipo o variante para esta sesión (también se guarda en tu historial y en la búsqueda de YouTube).',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in presets)
                      ChoiceChip(
                        label: Text(preset),
                        selected: log.notes == preset,
                        onSelected: (_) => Navigator.pop(context, preset),
                      ),
                    if (log.notes != null && log.notes!.isNotEmpty)
                      ActionChip(
                        avatar: const Icon(Icons.clear, size: 16),
                        label: const Text('Quitar variación'),
                        onPressed: () => Navigator.pop(context, ''),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        decoration: const InputDecoration(
                          labelText: 'Otra variación personalizada',
                          hintText: 'Ej. Mochila 10 kg, banda negra...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, controller.text.trim()),
                      child: const Text('Aplicar'),
                    ),
                  ],
                ),
                const Divider(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, '__SWAP__'),
                    icon: const Icon(Icons.find_replace_rounded),
                    label: const Text(
                      'Sustituir por otro ejercicio del catálogo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;

    if (result == '__SWAP__') {
      final picked = await Navigator.push<List<ExerciseConfigModel>>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ExercisePickerScreen(trainingTypeIds: widget.day.trainingTypeIds),
        ),
      );
      if (picked == null || picked.isEmpty || !mounted) return;
      final newExId = picked.first.exerciseId;
      final repo = ref.read(trainingRepositoryProvider);
      final found = repo
          .getExercises()
          .where((e) => e.id == newExId)
          .firstOrNull;
      setState(() {
        if (found != null) _details[newExId] = found;
        _configs[_currentExerciseIndex] = _configs[_currentExerciseIndex]
            .copyWith(exerciseId: newExId);
      });
      ref
          .read(workoutSessionProvider.notifier)
          .replaceExercise(log.id!, newExId);
      return;
    }

    ref
        .read(workoutSessionProvider.notifier)
        .setExerciseVariation(log.id!, result);
  }

  void _deleteSet(ExerciseLogModel log, int setIndex) {
    if (_activeSetIndex != null) {
      if (_activeSetIndex == setIndex) {
        setState(() {
          _activeSetIndex = null;
          _input = null;
        });
      } else if (_activeSetIndex! > setIndex) {
        setState(() => _activeSetIndex = _activeSetIndex! - 1);
      }
    }
    ref
        .read(workoutSessionProvider.notifier)
        .removeSetFromExercise(log.id!, setIndex);
  }

  Future<String?> _showSetVariationPicker({
    String? initial,
    bool canDelete = false,
  }) async {
    const presets = [
      'Con liga asistida',
      'Drop set',
      'Con mochila',
      'Con banda de resistencia',
      'Con lastre',
      'Al fallo / AMRAP',
      'Parciales',
      'Tempo lento',
    ];
    final controller = TextEditingController(text: initial ?? '');
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.viewInsetsOf(context).bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Opciones de la serie',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in presets)
                    ChoiceChip(
                      label: Text(preset),
                      selected: initial == preset,
                      onSelected: (_) => Navigator.pop(context, preset),
                    ),
                  if (initial != null && initial.isNotEmpty)
                    ActionChip(
                      avatar: const Icon(Icons.clear, size: 16),
                      label: const Text('Quitar variación'),
                      onPressed: () => Navigator.pop(context, ''),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        labelText: 'Otra variación',
                        hintText: 'Ej. Liga roja, pausa 2s...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () =>
                        Navigator.pop(context, controller.text.trim()),
                    child: const Text('Aplicar'),
                  ),
                ],
              ),
              const Divider(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFECFDF5),
                    foregroundColor: const Color(0xFF15803D),
                  ),
                  onPressed: () => Navigator.pop(context, '__EVIDENCE__'),
                  icon: const Icon(Icons.videocam_rounded, size: 18),
                  label: const Text('Evidencia y contador IA de esta serie'),
                ),
              ),
              if (canDelete) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB91C1C),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                    ),
                    onPressed: () => Navigator.pop(context, '__DELETE__'),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Eliminar esta serie'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    controller.dispose();
    return picked;
  }

  Future<void> _showSupersetSheet(
    WorkoutSessionModel session,
    int currentIndex,
    ExerciseLogModel currentLog,
  ) async {
    final notifier = ref.read(workoutSessionProvider.notifier);
    final currentGroup = notifier.supersetGroupFor(currentLog.id!);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                currentGroup != null
                    ? 'Biserie / Serie compuesta $currentGroup'
                    : 'Vincular en Biserie / Serie compuesta',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Elige otro ejercicio de esta sesión para alternarlo en biserie o triserie.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: session.exercises.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    if (index == currentIndex) return const SizedBox.shrink();
                    final other = session.exercises[index];
                    final otherName =
                        _details[other.exerciseId]?.name ??
                        'Ejercicio ${index + 1}';
                    final otherGroup = notifier.supersetGroupFor(other.id!);
                    final linkedHere =
                        currentGroup != null && otherGroup == currentGroup;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: linkedHere
                            ? const Color(0xFFE0F2FE)
                            : const Color(0xFFF4F3FA),
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: linkedHere
                                ? const Color(0xFF0369A1)
                                : _heroDark,
                          ),
                        ),
                      ),
                      title: Text(
                        otherName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: otherGroup != null
                          ? Text('En grupo $otherGroup')
                          : null,
                      trailing: linkedHere
                          ? const Icon(
                              Icons.link_rounded,
                              color: Color(0xFF0369A1),
                            )
                          : const Icon(Icons.add_link_rounded),
                      onTap: () {
                        notifier.linkSuperset(currentLog.id!, other.id!);
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
              if (currentGroup != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB91C1C),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                    ),
                    onPressed: () {
                      notifier.unlinkSuperset(currentLog.id!);
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.link_off_rounded, size: 18),
                    label: const Text('Desvincular de la biserie'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDropSetSheet(ExerciseLogModel log, int setIndex) async {
    final setLog = log.sets[setIndex];
    final firstLoadCtrl = TextEditingController(
      text: setLog.weightKg != null && setLog.weightKg! > 0
          ? '+${setLog.weightKg!.toStringAsFixed(setLog.weightKg! % 1 == 0 ? 0 : 1)} kg'
          : 'PC',
    );
    final firstRepsCtrl = TextEditingController(
      text: setLog.reps?.toString() ?? '10',
    );
    final drop1LoadCtrl = TextEditingController(text: 'Liga asistida');
    final drop1RepsCtrl = TextEditingController(text: '10');
    final drop2LoadCtrl = TextEditingController();
    final drop2RepsCtrl = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.viewInsetsOf(context).bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Configurar Drop Set',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Indica con qué peso, lastre o liga hiciste cada bajada y sus repeticiones.',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: firstLoadCtrl,
                        decoration: const InputDecoration(
                          labelText: '1ª carga / variante',
                          hintText: 'Ej. +15 kg, PC, mochila',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: firstRepsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Reps'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: drop1LoadCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Drop 1 (bajada)',
                          hintText: 'Ej. PC, liga asistida, -5 kg',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: drop1RepsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Reps'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: drop2LoadCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Drop 2 (opcional)',
                          hintText: 'Ej. Liga más gruesa',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: drop2RepsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Reps'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Guardar Drop Set'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && mounted) {
      final parts = <String>[];
      final l1 = firstLoadCtrl.text.trim();
      final r1 = firstRepsCtrl.text.trim();
      if (l1.isNotEmpty || r1.isNotEmpty) {
        parts.add('${l1.isEmpty ? 'PC' : l1} × ${r1.isEmpty ? '?' : r1}');
      }
      final l2 = drop1LoadCtrl.text.trim();
      final r2 = drop1RepsCtrl.text.trim();
      if (l2.isNotEmpty || r2.isNotEmpty) {
        parts.add('${l2.isEmpty ? 'Drop' : l2} × ${r2.isEmpty ? '?' : r2}');
      }
      final l3 = drop2LoadCtrl.text.trim();
      final r3 = drop2RepsCtrl.text.trim();
      if (l3.isNotEmpty || r3.isNotEmpty) {
        parts.add('${l3.isEmpty ? 'Drop 2' : l3} × ${r3.isEmpty ? '?' : r3}');
      }
      final summary = 'Drop: ${parts.join(' → ')}';
      final parsedFirstWeight = double.tryParse(
        l1.replaceAll(RegExp(r'[^0-9.]'), ''),
      );
      final parsedFirstReps = int.tryParse(r1);
      final notifier = ref.read(workoutSessionProvider.notifier);
      notifier.updateSetLog(
        log.id!,
        setIndex,
        setLog.copyWith(
          isDropSet: true,
          weightKg: parsedFirstWeight ?? setLog.weightKg,
          reps: parsedFirstReps ?? setLog.reps,
        ),
      );
      notifier.setVariationForSet(log.id!, setIndex, summary);
    }

    firstLoadCtrl.dispose();
    firstRepsCtrl.dispose();
    drop1LoadCtrl.dispose();
    drop1RepsCtrl.dispose();
    drop2LoadCtrl.dispose();
    drop2RepsCtrl.dispose();
  }

  Future<void> _addSetWithVariation(ExerciseLogModel log) async {
    final variation = await _showSetVariationPicker();
    if (variation == null || !mounted) return;
    final isDrop = variation.toLowerCase().contains('drop');
    ref
        .read(workoutSessionProvider.notifier)
        .addSetToExercise(
          log.id!,
          isDropSet: isDrop,
          variation: variation.isEmpty ? null : variation,
        );
    if (isDrop && mounted) {
      final updatedLog = ref
          .read(workoutSessionProvider)
          ?.exercises
          .where((e) => e.id == log.id)
          .firstOrNull;
      if (updatedLog != null && updatedLog.sets.isNotEmpty) {
        await _showDropSetSheet(updatedLog, updatedLog.sets.length - 1);
      }
    }
  }

  Future<void> _pickVariationForSet(
    ExerciseLogModel log,
    int setIndex, {
    String? currentVariation,
    bool canDelete = false,
  }) async {
    final variation = await _showSetVariationPicker(
      initial: currentVariation,
      canDelete: canDelete,
    );
    if (variation == null || !mounted) return;
    if (variation == '__DELETE__') {
      _deleteSet(log, setIndex);
      return;
    }
    if (variation == '__EVIDENCE__') {
      final session = ref.read(workoutSessionProvider);
      if (session == null) return;
      await _openEvidenceForExercise(
        session: session,
        log: log,
        exerciseName: _details[log.exerciseId]?.name ?? 'Ejercicio',
        setIndex: setIndex,
        variation: currentVariation ?? log.notes,
      );
      return;
    }
    ref
        .read(workoutSessionProvider.notifier)
        .setVariationForSet(log.id!, setIndex, variation);
  }

  Future<void> _openEvidenceForExercise({
    required WorkoutSessionModel session,
    required ExerciseLogModel log,
    required String exerciseName,
    int? setIndex,
    String? variation,
  }) async {
    final targetIndex =
        setIndex ??
        (() {
          final firstPending = log.sets.indexWhere((s) => !s.isCompleted);
          return firstPending == -1 ? log.sets.length - 1 : firstPending;
        })();
    final targetSet = targetIndex >= 0 && targetIndex < log.sets.length
        ? log.sets[targetIndex]
        : null;

    final result = await showExerciseEvidenceSheet(
      context,
      sessionId: session.id ?? session.localId ?? 'session',
      exerciseId: log.exerciseId,
      exerciseName: exerciseName,
      setIndex: setIndex ?? targetIndex,
      targetReps: targetSet?.reps,
      variation: variation,
    );
    if (result == null || !mounted) return;

    final notifier = ref.read(workoutSessionProvider.notifier);
    if (result.appliedReps != null &&
        targetSet != null &&
        targetIndex >= 0 &&
        targetIndex < log.sets.length) {
      notifier.updateSetLog(
        log.id!,
        targetIndex,
        targetSet.copyWith(reps: result.appliedReps, isCompleted: true),
      );
      _startRestTimer(90);
    }
    if (result.evidenceRecord != null &&
        targetIndex >= 0 &&
        targetIndex < log.sets.length) {
      final ev = result.evidenceRecord!;
      final existing = notifier.variationForSet(log.id!, targetIndex);
      final badge = ev.verified
          ? 'Evidencia IA ✓${ev.formScore != null ? ' (${ev.formScore!.toStringAsFixed(1)}/10)' : ''}'
          : 'Evidencia guardada';
      if (existing == null || existing.isEmpty) {
        notifier.setVariationForSet(log.id!, targetIndex, badge);
      }
    }
  }

  Future<void> _addToSession() async {
    final repo = ref.read(trainingRepositoryProvider);
    final programs = [
      ...repo.getTemplates(),
      ...repo.getRoutines().map((r) => r.toSessionTemplate()),
    ];
    final selection = await showModalBottomSheet<WorkoutDayModel>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Agregar bloque o ejercicios',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Tu avance actual se conserva y el bloque nuevo se añade al final.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('Elegir ejercicios sueltos'),
              onTap: () => Navigator.pop(
                context,
                const WorkoutDayModel(id: 'custom', name: 'Ejercicios'),
              ),
            ),
            for (final program in programs)
              for (final day in program.days.where((d) => !d.isRestDay))
                ListTile(
                  leading: const Icon(Icons.fitness_center),
                  title: Text('${program.name} · ${day.name}'),
                  subtitle: Text('${day.exercises.length} ejercicios'),
                  onTap: () => Navigator.pop(context, day),
                ),
          ],
        ),
      ),
    );
    if (!mounted || selection == null) return;
    final configs = selection.exercises.isNotEmpty
        ? selection.exercises
        : await Navigator.push<List<ExerciseConfigModel>>(
            context,
            MaterialPageRoute(
              builder: (_) => ExercisePickerScreen(
                trainingTypeIds: selection.trainingTypeIds,
              ),
            ),
          );
    if (!mounted || configs == null || configs.isEmpty) return;
    final ids = configs.map((c) => c.exerciseId).toSet();
    final details = repo.getExercises().where((e) => ids.contains(e.id));
    setState(() {
      _currentExerciseIndex = _configs.length;
      _activeSetIndex = null;
      _configs.addAll(configs);
      for (final e in details) {
        _details[e.id] = e;
      }
    });
    ref.read(workoutSessionProvider.notifier).appendExercises(configs);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _currentExerciseIndex,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }
}

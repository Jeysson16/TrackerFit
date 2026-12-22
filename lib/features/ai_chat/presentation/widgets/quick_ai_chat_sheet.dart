import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/dictation_button.dart';
import '../../../../core/services/gemini_quick_chat_service.dart';
import '../../../nutrition/models/nutrition_consultation.dart';
import '../../../nutrition/presentation/providers/nutrition_provider.dart';
import '../../../nutrition/presentation/screens/nutrition_consultant_screen.dart';
import '../../../nutrition/repositories/food_repository.dart';
import '../../../training/models/workout_session_model.dart';
import '../../../training/providers/workout_session_provider.dart';
import '../../../training/services/periodization_service.dart';
import '../../../training/services/training_progress_service.dart';

Future<void> showQuickAiChatSheet(
  BuildContext context, {
  QuickAiMode initialMode = QuickAiMode.general,
  WorkoutSessionModel? activeSession,
  String? exerciseName,
  String? prescription,
  DateTime? nutritionDate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => QuickAiChatSheet(
      initialMode: initialMode,
      activeSession: activeSession,
      exerciseName: exerciseName,
      prescription: prescription,
      nutritionDate: nutritionDate,
    ),
  );
}

class QuickAiChatSheet extends ConsumerStatefulWidget {
  const QuickAiChatSheet({
    super.key,
    this.initialMode = QuickAiMode.general,
    this.activeSession,
    this.exerciseName,
    this.prescription,
    this.nutritionDate,
  });

  final QuickAiMode initialMode;
  final WorkoutSessionModel? activeSession;
  final String? exerciseName;
  final String? prescription;
  final DateTime? nutritionDate;

  @override
  ConsumerState<QuickAiChatSheet> createState() => _QuickAiChatSheetState();
}

class _QuickAiChatSheetState extends ConsumerState<QuickAiChatSheet> {
  late QuickAiMode _mode = widget.initialMode;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<Map<String, dynamic>> _gatherContext(QuickAiMode mode) async {
    final contextMap = <String, dynamic>{
      'fecha': (widget.nutritionDate ?? DateTime.now()).toIso8601String(),
      'modo': mode.name,
    };

    final userId = ref.read(currentUserIdProvider);
    WorkoutSessionModel? session = widget.activeSession;
    if (session == null &&
        (mode == QuickAiMode.workout || mode == QuickAiMode.general)) {
      try {
        session = ref.read(workoutSessionProvider);
      } catch (_) {}
    }

    if (session != null &&
        (mode == QuickAiMode.workout || mode == QuickAiMode.general)) {
      contextMap['sesion_activa'] = {
        'nombre': session.name,
        if (widget.exerciseName != null)
          'ejercicio_actual': widget.exerciseName,
        if (widget.prescription != null) 'prescripcion': widget.prescription,
        'series': session.exercises.map((e) => e.toJson()).toList(),
      };
    }

    if (userId != null && userId.isNotEmpty) {
      if (mode == QuickAiMode.workout || mode == QuickAiMode.general) {
        try {
          final plan = await ref
              .read(periodizationServiceProvider)
              .getActivePlan(userId: userId);
          if (plan != null) {
            final week = plan.currentWeek;
            contextMap['plan_entrenamiento'] = {
              'nombre': plan.planName,
              'objetivo': plan.goal,
              'semana_actual': week,
              'total_semanas': plan.totalWeeks,
              'sesiones_completadas': plan.completedSessionCount,
              'recomendacion_reciente': plan.latestRecommendation,
              'microciclo': plan.microcycles
                  .where((m) => m.weekNumber == week)
                  .firstOrNull
                  ?.toJson(),
            };
          }
        } catch (_) {}

        try {
          final recentWorkouts = ref
              .read(trainingProgressServiceProvider)
              .getSummaries()
              .where((s) => s.userId == userId)
              .toList()
              .reversed
              .take(5)
              .map((s) => s.toJson())
              .toList();
          if (recentWorkouts.isNotEmpty) {
            contextMap['entrenamientos_recientes'] = recentWorkouts;
          }
        } catch (_) {}
      }

      if (mode == QuickAiMode.nutrition || mode == QuickAiMode.general) {
        try {
          final DateTime date =
              widget.nutritionDate ?? ref.read(selectedDateProvider);
          final targets = await ref.read(nutritionTargetsProvider.future);
          final selectedDate = ref.read(selectedDateProvider);
          final meals = DateUtils.isSameDay(date, selectedDate)
              ? await ref.read(dailyLogsProvider.future)
              : await ref
                    .read(foodRepositoryProvider)
                    .getDailyLogs(date, userId)
                    .timeout(const Duration(seconds: 6));
          contextMap['nutricion'] = buildNutritionConsultationContext(
            date: date,
            targets: targets,
            meals: meals,
          );
        } catch (_) {
          try {
            final summary = ref.read(nutritionSummaryProvider);
            contextMap['resumen_macros_hoy'] = summary;
          } catch (_) {}
        }
      }
    }

    return contextMap;
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (_sending || text.isEmpty) return;

    final service = ref.read(geminiQuickChatServiceProvider);
    final currentMessages = ref.read(quickAiChatHistoryProvider(_mode));

    final userMessage = QuickAiMessage(
      id: const Uuid().v4(),
      role: 'user',
      text: text,
      createdAt: DateTime.now(),
    );
    final updatedWithUser = [...currentMessages, userMessage];

    ref.read(quickAiChatHistoryProvider(_mode).notifier).state =
        updatedWithUser;
    _input.clear();
    setState(() {
      _sending = true;
      _error = null;
    });
    _scrollToEnd();

    if (!service.isConfigured) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = 'El chat con IA no está disponible en este momento.';
        });
      }
      return;
    }

    try {
      final ctx = await _gatherContext(_mode);
      final answer = await service.sendMessage(
        mode: _mode,
        context: ctx,
        history: updatedWithUser,
      );
      if (!mounted) return;
      final modelMessage = QuickAiMessage(
        id: const Uuid().v4(),
        role: 'model',
        text: answer,
        createdAt: DateTime.now(),
      );
      ref.read(quickAiChatHistoryProvider(_mode).notifier).state = [
        ...updatedWithUser,
        modelMessage,
      ];
    } catch (e) {
      if (mounted) {
        setState(() {
          _error =
              'No se pudo responder ahora. Revisa tu conexión e inténtalo de nuevo.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToEnd();
      }
    }
  }

  List<String> _suggestionsFor(QuickAiMode mode) {
    return switch (mode) {
      QuickAiMode.workout => [
        '¿Subo o mantengo peso en esta serie?',
        'Dame una alternativa si siento molestia',
        '¿Cuánto tiempo debería descansar?',
        'Consejo técnico rápido para este ejercicio',
      ],
      QuickAiMode.nutrition => [
        '¿Qué me falta comer hoy según mis macros?',
        'Sugiere una comida rápida alta en proteína',
        'Snack ligero cuidando mi salud digestiva',
        '¿Cómo puedo cerrar mejor mi cena hoy?',
      ],
      QuickAiMode.general => [
        '¿Cómo voy hoy con entreno y alimentación?',
        '¿Qué debería comer antes o después de entrenar?',
        'Dame un consejo rápido de recuperación',
        '¿Cómo ajusto mi día si tengo poco tiempo?',
      ],
    };
  }

  ({Color bg, Color accent, String title, String subtitle}) _themeFor(
    QuickAiMode mode,
  ) {
    return switch (mode) {
      QuickAiMode.workout => (
        bg: const Color(0xff222038),
        accent: const Color(0xffcfc6ff),
        title: 'Chat rápido · Rutina',
        subtitle: widget.exerciseName != null
            ? 'En vivo: ${widget.exerciseName}'
            : 'Coach IA para tu entrenamiento',
      ),
      QuickAiMode.nutrition => (
        bg: const Color(0xff123c32),
        accent: const Color(0xffb2e9aa),
        title: 'Chat rápido · Alimentación',
        subtitle: 'Macros, comidas y salud digestiva',
      ),
      QuickAiMode.general => (
        bg: const Color(0xff172324),
        accent: const Color(0xffb2e9aa),
        title: 'Chat rápido IA',
        subtitle: 'Entrenamiento y alimentación en un toque',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(quickAiChatHistoryProvider(_mode));
    final visual = _themeFor(_mode);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: FractionallySizedBox(
        heightFactor: 0.82,
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xfff7f7f5),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: visual.bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 14),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: visual.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            color: visual.accent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                visual.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              Text(
                                visual.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_mode == QuickAiMode.nutrition)
                          IconButton(
                            tooltip: 'Abrir consultor completo',
                            onPressed: () {
                              final DateTime date =
                                  widget.nutritionDate ??
                                  ref.read(selectedDateProvider);
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      NutritionConsultantScreen(date: date),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.open_in_full_rounded,
                              color: Colors.white70,
                              size: 20,
                            ),
                          ),
                        if (messages.isNotEmpty)
                          IconButton(
                            tooltip: 'Limpiar chat',
                            onPressed: _sending
                                ? null
                                : () {
                                    ref
                                            .read(
                                              quickAiChatHistoryProvider(
                                                _mode,
                                              ).notifier,
                                            )
                                            .state =
                                        const [];
                                    setState(() => _error = null);
                                  },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.white70,
                              size: 20,
                            ),
                          ),
                        IconButton(
                          tooltip: 'Cerrar',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _modeChip(
                            mode: QuickAiMode.general,
                            label: 'General',
                            icon: Icons.bolt_rounded,
                            accent: visual.accent,
                          ),
                          const SizedBox(width: 8),
                          _modeChip(
                            mode: QuickAiMode.workout,
                            label: 'Rutina',
                            icon: Icons.fitness_center_rounded,
                            accent: visual.accent,
                          ),
                          const SizedBox(width: 8),
                          _modeChip(
                            mode: QuickAiMode.nutrition,
                            label: 'Alimentación',
                            icon: Icons.restaurant_rounded,
                            accent: visual.accent,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  children: [
                    if (messages.isEmpty) ...[
                      Text(
                        'Preguntas rápidas',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final suggestion in _suggestionsFor(_mode))
                            ActionChip(
                              backgroundColor: Colors.white,
                              side: BorderSide(color: Colors.grey.shade300),
                              avatar: Icon(
                                Icons.auto_awesome_outlined,
                                size: 16,
                                color: visual.bg,
                              ),
                              label: Text(
                                suggestion,
                                style: const TextStyle(fontSize: 13),
                              ),
                              onPressed: _sending
                                  ? null
                                  : () => _send(suggestion),
                            ),
                        ],
                      ),
                    ],
                    for (final message in messages)
                      Align(
                        alignment: message.role == 'user'
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 320),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: message.role == 'user'
                                ? visual.bg
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: message.role == 'user'
                                ? null
                                : Border.all(color: Colors.grey.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                message.role == 'user'
                                    ? 'Tú'
                                    : 'IA TrackerFit',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: message.role == 'user'
                                      ? Colors.white70
                                      : Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              SelectableText(
                                message.text,
                                style: TextStyle(
                                  height: 1.38,
                                  color: message.role == 'user'
                                      ? Colors.white
                                      : Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_sending)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text('Pensando respuesta…'),
                          ],
                        ),
                      ),
                    if (_error != null)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Colors.red.shade700,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: Colors.red.shade800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 3,
                        enabled: !_sending,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xfff4f5f2),
                          hintText: _mode == QuickAiMode.workout
                              ? 'Pregunta sobre tu serie, peso o técnica…'
                              : _mode == QuickAiMode.nutrition
                              ? 'Pregunta por macros, comidas o recetas…'
                              : 'Pregúntale rápido a tu IA…',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    DictationButton(controller: _input, enabled: !_sending),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: visual.bg,
                        foregroundColor: Colors.white,
                      ),
                      tooltip: 'Enviar',
                      onPressed: _sending ? null : () => _send(),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeChip({
    required QuickAiMode mode,
    required String label,
    required IconData icon,
    required Color accent,
  }) {
    final selected = _mode == mode;
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? const Color(0xff172324) : Colors.white70,
      ),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: selected ? const Color(0xff172324) : Colors.white,
      ),
      selectedColor: accent,
      backgroundColor: Colors.white.withValues(alpha: 0.12),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      onSelected: (_) {
        if (_mode != mode) {
          setState(() {
            _mode = mode;
            _error = null;
          });
        }
      },
    );
  }
}

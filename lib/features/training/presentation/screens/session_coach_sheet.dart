import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/dictation_button.dart';
import '../../../../core/services/gemini_training_service.dart';
import '../../models/workout_session_model.dart';
import '../../services/periodization_service.dart';

class SessionCoachSheet extends ConsumerStatefulWidget {
  const SessionCoachSheet({
    super.key,
    required this.session,
    required this.exerciseName,
    this.prescription,
  });
  final WorkoutSessionModel session;
  final String exerciseName;
  final String? prescription;

  @override
  ConsumerState<SessionCoachSheet> createState() => _SessionCoachSheetState();
}

class _SessionCoachSheetState extends ConsumerState<SessionCoachSheet> {
  final question = TextEditingController();
  String answer = '';
  bool busy = false;

  Future<void> _ask() async {
    final text = question.text.trim();
    if (text.isEmpty || busy) return;
    setState(() {
      busy = true;
      answer = '';
    });
    try {
      final coach = ref.read(geminiTrainingCoachProvider);
      final plans = await ref
          .read(periodizationServiceProvider)
          .getPlans(userId: widget.session.userId);
      final plan = plans
          .where(
            (p) =>
                p.status == 'active' &&
                (p.templateId == widget.session.routineId ||
                    p.templateIds.contains(widget.session.routineId)),
          )
          .firstOrNull;
      final week = plan?.currentWeek;
      final result = await coach.consultWorkout(text, {
        'sesion': widget.session.name,
        'ejercicio_actual': widget.exerciseName,
        'prescripcion': widget.prescription,
        'series': widget.session.exercises.map((e) => e.toJson()).toList(),
        if (plan != null) ...{
          'macrociclo': plan.planName,
          'objetivo': plan.goal,
          'total_semanas': plan.totalWeeks,
          'mesociclos': plan.mesocycles.map((m) => m.toJson()).toList(),
          'microciclo': plan.microcycles
              .where((m) => m.weekNumber == week)
              .firstOrNull
              ?.toJson(),
          'sesiones_completadas': plan.completedSessionCount,
          'recomendacion_reciente': plan.latestRecommendation,
        },
      });
      if (mounted) setState(() => answer = result);
    } catch (_) {
      if (mounted)
        setState(
          () => answer = 'No se pudo consultar a Gemini. Inténtalo de nuevo.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    question.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        20,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Asistente de sesión',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(widget.exerciseName),
          const SizedBox(height: 12),
          TextField(
            controller: question,
            maxLines: 3,
            enabled: !busy,
            decoration: InputDecoration(
              labelText: 'Pregunta por tu sesión o tus ciclos',
              suffixIcon: DictationButton(controller: question, enabled: !busy),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: busy ? null : _ask,
            child: Text(busy ? 'Consultando…' : 'Consultar a Gemini'),
          ),
          if (answer.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: SelectableText(answer),
            ),
        ],
      ),
    ),
  );
}

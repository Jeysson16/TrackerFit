import 'package:flutter/material.dart';
import '../../../../core/services/dictation_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/gemini_nutrition_service.dart';
import '../../../training/services/periodization_service.dart';
import '../../../training/services/training_progress_service.dart';
import '../../models/nutrition_consultation.dart';
import '../../repositories/food_repository.dart';
import '../../repositories/nutrition_consultation_repository.dart';
import '../providers/nutrition_provider.dart';

class NutritionConsultantScreen extends ConsumerStatefulWidget {
  final DateTime date;

  const NutritionConsultantScreen({super.key, required this.date});

  @override
  ConsumerState<NutritionConsultantScreen> createState() =>
      _NutritionConsultantScreenState();
}

class _NutritionConsultantScreenState
    extends ConsumerState<NutritionConsultantScreen> {
  final _question = TextEditingController();
  final _scroll = ScrollController();
  List<NutritionMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      setState(() {
        _loading = false;
        _error = 'Inicia sesión para consultar tu plan.';
      });
      return;
    }
    try {
      final messages = await ref
          .read(nutritionConsultationRepositoryProvider)
          .load(userId);
      if (mounted) setState(() => _messages = messages);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo cargar la conversación anterior.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
      _scrollToEnd();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? example]) async {
    final question = (example ?? _question.text).trim();
    if (_sending || _loading || question.isEmpty) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || userId.isEmpty) return;
    final service = ref.read(geminiNutritionServiceProvider);
    if (!service.isConfigured) {
      setState(
        () => _error =
            'El consultor Gemini no está configurado en esta instalación.',
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      if (_messages.isEmpty ||
          _messages.last.role != 'user' ||
          _messages.last.text != question) {
        _messages = [
          ..._messages,
          NutritionMessage(
            id: const Uuid().v4(),
            role: 'user',
            text: question,
            createdAt: DateTime.now(),
          ),
        ];
      }
    });
    _question.clear();
    _scrollToEnd();
    try {
      final repository = ref.read(nutritionConsultationRepositoryProvider);
      await repository.save(userId, _messages);
      if (!mounted) return;
      final targets = await ref.read(nutritionTargetsProvider.future);
      if (!mounted) return;
      final meals = await ref
          .read(foodRepositoryProvider)
          .getDailyLogs(widget.date, userId)
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      final plan = await ref
          .read(periodizationServiceProvider)
          .getActivePlan(userId: userId);
      if (!mounted) return;
      final recentWorkouts = ref
          .read(trainingProgressServiceProvider)
          .getSummaries()
          .where((summary) => summary.userId == userId)
          .toList()
          .reversed
          .take(7)
          .map((summary) => summary.toJson())
          .toList();
      final context = buildNutritionConsultationContext(
        date: widget.date,
        targets: targets,
        meals: meals,
        trainingPlan: plan == null
            ? null
            : {
                'name': plan.planName,
                'goal': plan.goal,
                'current_week': plan.currentWeek,
                'sessions_per_week': plan.expectedSessionsPerWeek,
                'recommendation': plan.latestRecommendation,
                'current_microcycle': plan.microcycles
                    .where((week) => week.weekNumber == plan.currentWeek)
                    .firstOrNull
                    ?.toJson(),
              },
        recentWorkouts: recentWorkouts,
      );
      final answer = await service.consultPlan(
        context: context,
        messages: _messages,
      );
      if (!mounted) return;
      setState(
        () => _messages = [
          ..._messages,
          NutritionMessage(
            id: const Uuid().v4(),
            role: 'model',
            text: answer,
            createdAt: DateTime.now(),
          ),
        ],
      );
      await repository.save(userId, _messages);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo completar la consulta. Revisa tu conexión y vuelve a intentarlo.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToEnd();
    }
  }

  @override
  void dispose() {
    _question.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final date = '${widget.date.day}/${widget.date.month}/${widget.date.year}';
    return Scaffold(
      appBar: AppBar(title: const Text('Consultor nutricional')),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: Colors.blueGrey.shade50,
              padding: const EdgeInsets.all(16),
              child: Text(
                'Gemini · $date\nUsa tus metas, comidas registradas, salud digestiva y plan de entrenamiento. Las porciones y macros sugeridos son estimaciones.',
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_messages.isEmpty) ...[
                          const Text(
                            '¿Qué te gustaría consultar?',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final example in [
                            '¿Cómo voy con mi plan y qué me falta comer hoy?',
                            'Sugiere una cena con lo que me falta de macros.',
                            '¿Qué receta o bebida puedo preparar considerando mi salud digestiva?',
                          ])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: OutlinedButton(
                                onPressed: _sending
                                    ? null
                                    : () => _send(example),
                                child: Text(example),
                              ),
                            ),
                        ],
                        for (final message in _messages)
                          Align(
                            alignment: message.role == 'user'
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 600),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: message.role == 'user'
                                    ? Colors.black
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    message.role == 'user'
                                        ? 'Tú'
                                        : 'Consultor Gemini',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: message.role == 'user'
                                          ? Colors.white70
                                          : Colors.blueGrey,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  SelectableText(
                                    message.text,
                                    style: TextStyle(
                                      height: 1.4,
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
                            padding: EdgeInsets.all(16),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text('Consultando tu plan…'),
                              ],
                            ),
                          ),
                        if (_error != null) ...[
                          Text(
                            _error!,
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                          if (!_sending && _messages.lastOrNull?.role == 'user')
                            TextButton(
                              onPressed: () => _send(_messages.last.text),
                              child: const Text('Reintentar'),
                            ),
                        ],
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _question,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      enabled: !_loading && !_sending,
                      decoration: const InputDecoration(
                        hintText: 'Pregunta por tu plan, comidas o recetas',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DictationButton(
                    controller: _question,
                    enabled: !_sending && !_loading,
                  ),
                  IconButton.filled(
                    onPressed: _sending || _loading ? null : () => _send(),
                    tooltip: 'Enviar consulta',
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

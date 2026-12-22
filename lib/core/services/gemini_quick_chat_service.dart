import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import 'app_config.dart';

enum QuickAiMode { general, workout, nutrition }

class QuickAiMessage {
  const QuickAiMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String role; // 'user' | 'model'
  final String text;
  final DateTime createdAt;
}

final geminiQuickChatServiceProvider = Provider(
  (ref) => GeminiQuickChatService(AppConfig.geminiApiKey),
);

final quickAiChatHistoryProvider =
    StateProvider.family<List<QuickAiMessage>, QuickAiMode>(
      (ref, mode) => const [],
    );

class GeminiQuickChatService {
  GeminiQuickChatService(this.apiKey);

  final String apiKey;

  bool get isConfigured => apiKey.isNotEmpty;

  Future<String> sendMessage({
    required QuickAiMode mode,
    required Map<String, dynamic> context,
    required List<QuickAiMessage> history,
  }) async {
    if (!isConfigured) {
      throw StateError(
        'El chat rápido IA no está disponible en este momento.',
      );
    }

    final systemPrompt = switch (mode) {
      QuickAiMode.workout => '''
Eres el coach rápido en vivo de TrackerFit (Tracker). Responde en español, directo al grano (máximo ~140 palabras) para que el usuario pueda leerlo entre series.
Usa los datos reales de la sesión en curso, ejercicio actual, series completadas, prescripción y plan activo.
Distingue objetivos de series completadas, no inventes marcas ni modifiques registros. Si reporta dolor agudo o lesión, recomienda detener el ejercicio y consultar a un profesional.
Contexto actualizado: ${jsonEncode(context)}
''',
      QuickAiMode.nutrition => '''
Eres el asistente nutricional rápido de TrackerFit (NutriApp). Responde en español de forma clara y práctica (máximo ~180 palabras).
Usa las metas actuales, el consumo del día, el saldo de macros, las comidas registradas, la salud digestiva declarada y el entrenamiento reciente proporcionados.
Prioriza la salud digestiva declarada, alimentos que causan molestias e indicaciones médicas sobre alcanzar macros. No diagnostiques ni impongas prohibiciones universales. Las porciones y macros sugeridos son estimaciones.
Contexto actualizado: ${jsonEncode(context)}
''',
      QuickAiMode.general => '''
Eres el asistente rápido integral de TrackerFit (combina entrenamiento en Tracker y alimentación en NutriApp). Responde en español, práctico, motivador y conciso (máximo ~180 palabras).
Usa el contexto real disponible de metas nutricionales, comidas de hoy, plan de entrenamiento y sesión activa si existe. No inventes datos ni diagnostiques condiciones médicas.
Contexto actualizado: ${jsonEncode(context)}
''',
    };

    final model = GenerativeModel(
      model: AppConfig.geminiModel,
      apiKey: apiKey,
      generationConfig: GenerationConfig(maxOutputTokens: 900),
      systemInstruction: Content.system(systemPrompt),
    );

    final recent = history
        .skip(history.length > 10 ? history.length - 10 : 0)
        .toList();
    while (recent.isNotEmpty && recent.first.role != 'user') {
      recent.removeAt(0);
    }

    final response = await model
        .generateContent([
          for (final message in recent)
            Content(message.role == 'model' ? 'model' : 'user', [
              TextPart(message.text),
            ]),
        ])
        .timeout(const Duration(seconds: 60));

    final answer = response.text?.trim();
    if (answer == null || answer.isEmpty) {
      throw StateError(
        'Gemini no devolvió una respuesta. Intenta reformular tu pregunta.',
      );
    }
    return answer;
  }
}

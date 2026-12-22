import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import 'app_config.dart';

final geminiTrainingCoachProvider = Provider(
  (ref) => GeminiTrainingCoach(AppConfig.geminiApiKey),
);

class GeminiTrainingCoach {
  final String apiKey;
  late final GenerativeModel? _model;

  GeminiTrainingCoach(this.apiKey) {
    _model = apiKey.isEmpty
        ? null
        : GenerativeModel(model: AppConfig.geminiModel, apiKey: apiKey);
  }

  bool get isConfigured => apiKey.isNotEmpty;

  Future<String> consultWorkout(
    String question,
    Map<String, dynamic> session,
  ) async {
    if (_model == null) throw StateError('Gemini no está configurado.');
    final result = await _model
        .generateContent([
          Content.text(
            'Responde en español a la pregunta sobre esta sesión y sus ciclos. Usa los registros como datos. '
            'Distingue objetivos de series completadas. Da una sugerencia breve, sin inventar marcas ni modificar registros. '
            'Contexto: ${jsonEncode(session)}. Pregunta: $question',
          ),
        ])
        .timeout(const Duration(seconds: 60));
    return result.text?.trim() ?? 'Gemini no devolvió texto.';
  }

  Future<String> analyzeSession({
    required String routineName,
    required double totalVolume,
    required double avgRpe,
    required String userNotes,
    Map<String, dynamic>? previousSessionStats,
  }) async {
    if (_model == null) {
      return 'El análisis IA no está disponible en este momento.';
    }

    final prompt =
        '''
    Actúa como un entrenador personal de alto rendimiento.
    El usuario completó la sesión '$routineName'.
    Datos actuales:
    - Volumen total: $totalVolume kg
    - RPE promedio: $avgRpe
    - Nota del usuario: '$userNotes'
    
    Datos de la sesión anterior: ${previousSessionStats != null ? jsonEncode(previousSessionStats) : 'No disponible'}
    
    Analiza brevemente el rendimiento comparado y da un consejo de recuperación específico.
    Máximo 50 palabras. Tono motivador pero técnico.
    ''';

    try {
      final content = [Content.text(prompt)];
      final response = await _model
          .generateContent(content)
          .timeout(const Duration(seconds: 60));
      return response.text ?? 'Buen trabajo, sigue así.';
    } catch (e) {
      return 'Error analizando sesión: $e';
    }
  }

  Future<Map<String, dynamic>> analyzeMesocycle({
    required List<Map<String, dynamic>>
    weeklyVolumes, // [{'muscle': 'chest', 'sets': 10, 'volume': 5000}...]
    required String userFeedback, // "Me duelen las rodillas"
  }) async {
    if (_model == null) {
      return {'error': 'El asistente IA no está disponible en este momento.'};
    }

    final prompt =
        '''
    Analiza el progreso de las últimas 4 semanas.
    Volúmenes semanales: ${jsonEncode(weeklyVolumes)}
    Feedback usuario: "$userFeedback"
    
    Reglas:
    1. Si hay sobrecarga progresiva (volumen sube), felicita.
    2. Si RPE baja y peso igual -> Sugerir subir carga.
    3. Si dolor articular + volumen alto -> Sugerir Deload.
    
    Devuelve SOLO un JSON con este formato (sin markdown):
    {
      "suggested_action": "increase_load" | "deload" | "maintain",
      "target_muscle": "muscle_name_or_all",
      "message": "Mensaje corto explicando la razón."
    }
    ''';

    try {
      final content = [Content.text(prompt)];
      final response = await _model
          .generateContent(
            content,
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
            ),
          )
          .timeout(const Duration(seconds: 60));
      final text = response.text
          ?.replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();

      if (text != null) {
        return jsonDecode(text);
      }
      return {'error': 'No response text'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> generatePeriodizedPlan({
    required String sportName,
    required String goal,
    required int totalWeeks,
    required String distributionLabel,
    required List<Map<String, dynamic>> workoutDays,
  }) async {
    if (_model == null) {
      return {'error': 'El asistente IA no está disponible en este momento.'};
    }

    final prompt =
        '''
    Diseña una periodización de entrenamiento para $sportName.
    Objetivo: $goal
    Duración: $totalWeeks semanas
    Distribución semanal: $distributionLabel
    Días base disponibles, con sus identificadores reales: ${jsonEncode(workoutDays)}
    Usa exclusivamente los id proporcionados como workout_day_id. Respeta los días de descanso y los training_type_ids de cada día.
    Incluye exactamente $totalWeeks microciclos, numerados consecutivamente desde 1. No inventes identificadores de ejercicios ni de días.

    Devuelve SOLO JSON válido con esta estructura:
    {
      "mesocycles": [
        {
          "id": "m1",
          "name": "Mesociclo 1",
          "focus": "texto corto",
          "start_week": 1,
          "end_week": 4,
          "target_volume": 0.9,
          "target_intensity": 0.8,
          "includes_deload": true
        }
      ],
      "microcycles": [
        {
          "id": "w1",
          "week_number": 1,
          "name": "Semana 1",
          "focus": "texto corto",
          "objective_summary": "texto corto",
          "is_deload": false,
          "scheduled_days": [
            {
              "day_name": "Lunes",
              "workout_day_id": "template-day-1",
              "workout_name": "Workout A",
              "training_type_ids": [],
              "prescription": "texto corto"
            }
          ]
        }
      ]
    }
    ''';

    try {
      final content = [Content.text(prompt)];
      final response = await _model
          .generateContent(
            content,
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
            ),
          )
          .timeout(const Duration(seconds: 60));
      final text = response.text
          ?.replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();

      if (text != null) {
        return jsonDecode(text);
      }
      return {'error': 'No response text'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> generateRoutineFromDictation({
    required String dictation,
    required List<Map<String, dynamic>> existingSports,
    required List<Map<String, dynamic>> existingTypes,
    required List<Map<String, dynamic>> existingExercises,
    required List<Map<String, dynamic>> existingMuscles,
  }) async {
    if (_model == null) {
      return {'error': 'El asistente IA no está disponible en este momento.'};
    }

    final prompt = '''
    Eres un entrenador experto y diseñador de programas de entrenamiento.
    El usuario dictó la siguiente rutina y distribución semanal en español:
    "$dictation"

    Catálogo existente (reutiliza estos IDs siempre que coincidan por nombre o intención; solo crea nuevos IDs si realmente no existen):
    - Deportes: ${jsonEncode(existingSports)}
    - Tipos de entrenamiento: ${jsonEncode(existingTypes)}
    - Grupos musculares: ${jsonEncode(existingMuscles)}
    - Ejercicios: ${jsonEncode(existingExercises)}

    Reglas:
    1. Incluye los 7 días de la semana usando weekday: 1=Lunes, 2=Martes, 3=Miércoles, 4=Jueves, 5=Viernes, 6=Sábado, 7=Domingo.
    2. Respeta exactamente el día de inicio y los días de descanso que indicó el usuario (por ejemplo, si dijo "Push Pull Legs desde domingo", Domingo es Push, Lunes Pull, Martes Legs, etc.).
    3. Si el usuario no especificó ejercicios exactos, sugiere 3 a 5 ejercicios apropiados para el deporte y enfoque de cada día activo, con series y repeticiones realistas.
    4. Si el usuario sí especificó ejercicios, series o repeticiones, respétalos fielmente.
    5. Devuelve SOLO JSON válido (sin markdown) con esta estructura exacta:
    {
      "sport": { "id": "sport_calisthenics", "name": "Calistenia", "description": "Breve descripción" },
      "routine_name": "Nombre claro de la rutina",
      "description": "Resumen corto de la distribución",
      "total_weeks": 8,
      "distribution_label": "Push / Pull / Legs (desde Domingo)",
      "training_types": [
        { "id": "type_id", "name": "Nombre del tipo", "description": "Breve descripción" }
      ],
      "exercises": [
        {
          "id": "ex_id",
          "name": "Nombre del ejercicio",
          "description": "Breve nota técnica",
          "primary_muscles": ["muscle_chest"],
          "training_type_ids": ["type_id"]
        }
      ],
      "days": [
        {
          "weekday": 7,
          "name": "Domingo: Push",
          "is_rest_day": false,
          "training_type_ids": ["type_id"],
          "exercises": [
            {
              "exercise_id": "ex_id",
              "prescription": "4 × 8-12",
              "sets": 4,
              "reps_min": 8,
              "reps_max": 12,
              "rir": 2,
              "rest_seconds": 90
            }
          ]
        }
      ]
    }
    ''';

    try {
      final response = await _model
          .generateContent(
            [Content.text(prompt)],
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
            ),
          )
          .timeout(const Duration(seconds: 60));
      final text = response.text
          ?.replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();
      if (text != null && text.isNotEmpty) {
        return Map<String, dynamic>.from(jsonDecode(text) as Map);
      }
      return {'error': 'No response text'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> verifyExerciseEvidence({
    required Uint8List mediaBytes,
    required String mimeType,
    required String exerciseName,
    int? targetReps,
    String? variation,
  }) async {
    if (_model == null) {
      return {'error': 'El asistente IA no está disponible en este momento.'};
    }

    final isVideo = mimeType.startsWith('video/');
    final prompt = '''
    Actúa como juez técnico y entrenador de fuerza y calistenia.
    Analiza esta ${isVideo ? 'evidencia en video' : 'foto de técnica'} del ejercicio "$exerciseName"${variation != null && variation.isNotEmpty ? ' (variación: $variation)' : ''}.
    ${targetReps != null ? 'Objetivo declarado de la serie: $targetReps repeticiones.' : ''}

    Instrucciones:
    1. Si es video: cuenta cuidadosamente cuántas repeticiones válidas con rango de movimiento completo se observan (counted_reps). Si no se ve ejercicio válido, pon 0 y verified=false.
    2. Si es foto: evalúa la alineación/postura actual, pon counted_reps en null y verified=true si la postura corresponde al ejercicio.
    3. Evalúa la técnica del 1.0 al 10.0 (form_score).
    4. Da un veredicto breve en español (posture_verdict) y 1 a 3 correcciones o consejos puntuales (corrections).

    Devuelve SOLO JSON válido (sin markdown):
    {
      "verified": true,
      "counted_reps": ${isVideo ? '10' : 'null'},
      "form_score": 8.5,
      "posture_verdict": "Buen rango de movimiento y control.",
      "corrections": ["Consejo técnico breve 1"],
      "summary": "10 reps válidas · Técnica 8.5/10"
    }
    ''';

    try {
      final response = await _model
          .generateContent(
            [
              Content.multi([
                TextPart(prompt),
                DataPart(mimeType, mediaBytes),
              ]),
            ],
            generationConfig: GenerationConfig(
              responseMimeType: 'application/json',
            ),
          )
          .timeout(const Duration(seconds: 90));
      final text = response.text
          ?.replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();
      if (text != null && text.isNotEmpty) {
        return Map<String, dynamic>.from(jsonDecode(text) as Map);
      }
      return {'error': 'Gemini no devolvió respuesta.'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }
}

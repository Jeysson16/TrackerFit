import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/services/app_config.dart';
import '../models/exercise_model.dart';
import '../repositories/training_repository.dart';

class ExerciseCatalogApi {
  ExerciseCatalogApi(this._client, this._repository);

  final http.Client _client;
  final TrainingRepository _repository;

  Future<int> syncToLocal() async {
    final baseUrl = AppConfig.exercisesApiUrl;
    if (baseUrl.isEmpty) return 0;

    final response = await _client
        .get(Uri.parse('$baseUrl/api/exercises'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError(
        'La API de ejercicios respondió ${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final data = List<Map<String, dynamic>>.from(
      (decoded['data'] as List<dynamic>? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    for (final item in data) {
      await _repository.saveExercise(_toExerciseModel(item));
    }
    return data.length;
  }

  ExerciseModel _toExerciseModel(Map<String, dynamic> item) {
    final instructions = <String, dynamic>{
      ...(item['instructions'] as Map? ?? const <String, dynamic>{}),
    };
    final language = AppConfig.preferredLanguage.toLowerCase();
    final primaryMuscles = _stringList(item['primary_muscles']);
    final secondaryMuscles = _stringList(item['secondary_muscles']);
    final target = item['target']?.toString();

    return ExerciseModel(
      id: item['id']?.toString() ?? '',
      name: item['name']?.toString() ?? 'Ejercicio sin nombre',
      // El catálogo es de ejercicios físicos generales y se integra al deporte
      // Gimnasio, que es el único filtro aplicable del modelo actual.
      sportId: 'sport_gym',
      description:
          instructions[language]?.toString() ??
          instructions['es']?.toString() ??
          instructions['en']?.toString() ??
          item['category']?.toString(),
      videoUrl: (item['image']?.toString().isNotEmpty ?? false)
          ? 'https://cdn.jsdelivr.net/gh/hasaneyldrm/exercises-dataset@main/${item['image']}'
          : item['image_url']?.toString(),
      primaryMuscles: <String>{
        if (target != null && target.isNotEmpty) target,
        ...primaryMuscles,
      }.toList(),
      secondaryMuscles: secondaryMuscles,
      trainingTypes: const [
        'type_gym_hypertrophy',
        'type_gym_strength',
        'type_gym_powerbuilding',
      ],
    );
  }

  List<String> _stringList(dynamic value) =>
      (value as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList();
}

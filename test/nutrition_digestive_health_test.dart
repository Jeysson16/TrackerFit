import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/app_auth_service.dart';
import 'package:smart_fit_ai/core/services/gemini_nutrition_service.dart';
import 'package:smart_fit_ai/features/nutrition/models/digestive_health.dart';
import 'package:smart_fit_ai/features/nutrition/models/food_product.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/providers/nutrition_provider.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/screens/food_logger_screen.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/widgets/digestive_health_fields.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/food_repository.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/nutrition_targets_repository.dart';

const _gastritis = DigestiveHealth(
  status: DigestiveHealthStatus.reported,
  condition: 'Gastritis',
  dietaryNotes: 'El café me causa molestias',
);
const _targets = NutritionTargets(
  calories: 2000,
  protein: 150,
  carbs: 200,
  fat: 70,
  digestiveHealth: _gastritis,
);

class _FoodRepository implements FoodRepository {
  @override
  Future<List<FoodProduct>> searchFood(String query) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TargetsRepository implements NutritionTargetsRepository {
  NutritionTargets saved = _targets;
  bool failSave = false;

  @override
  Future<NutritionTargets> getOrCreate(String userId) async => saved;

  @override
  Future<void> upsert(String userId, NutritionTargets targets) async {
    if (failSave) throw StateError('No connection');
    saved = targets;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NutritionService extends GeminiNutritionService {
  DigestiveHealth? receivedHealth;

  _NutritionService() : super('');

  @override
  Future<Map<String, dynamic>> suggestMeal({
    required String userPrompt,
    required Map<String, double> dailyTotals,
    required Map<String, double> dailyTargets,
    required DigestiveHealth digestiveHealth,
  }) async {
    receivedHealth = digestiveHealth;
    return {
      'meal_name': 'Comida de prueba',
      'notes': 'Sugerencia de prueba',
      'macros': {'calories': 400, 'protein': 30, 'carbs': 40, 'fat': 10},
    };
  }
}

void main() {
  test('Older targets do not imply absence of digestive conditions', () {
    final targets = NutritionTargets.fromJson({
      'calories': 2000,
      'protein': 150,
      'carbs': 200,
      'fat': 70,
    });
    expect(targets.digestiveHealth.status, DigestiveHealthStatus.unspecified);
    expect(targets.calories, 2000);
  });

  test('Digestive health survives storage and manual macro edits', () {
    final updated = NutritionTargets.fromJson(
      _targets.toJson(),
    ).copyWith(calories: 2200);
    expect(updated.calories, 2200);
    expect(updated.digestiveHealth.toJson(), _gastritis.toJson());
  });

  test('Removing a condition clears its stored details', () {
    final json = const DigestiveHealth(
      status: DigestiveHealthStatus.none,
      condition: 'Old condition',
      dietaryNotes: 'Old restrictions',
    ).toJson();
    expect(json['condition'], isEmpty);
    expect(json['dietary_notes'], isEmpty);
    expect(
      const DigestiveHealth(status: DigestiveHealthStatus.reported).isValid,
      isFalse,
    );
  });

  testWidgets('A reported condition requires details and can be removed', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    var health = const DigestiveHealth(status: DigestiveHealthStatus.reported);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: DigestiveHealthFields(
                    value: health,
                    onChanged: (value) => setState(() => health = value),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Indica la condición digestiva'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Gastritis');
    await tester.pump();
    expect(formKey.currentState!.validate(), isTrue);
    expect(health.condition, 'Gastritis');
    await tester.tap(
      find.byType(DropdownButtonFormField<DigestiveHealthStatus>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('No tengo una condición conocida').last);
    await tester.pumpAndSettle();
    expect(health.status, DigestiveHealthStatus.none);
    expect(health.condition, isEmpty);
    expect(find.text('¿Cuál o cuáles?'), findsNothing);
  });

  for (final failSave in [false, true]) {
    testWidgets(
      failSave
          ? 'Does not generate a suggestion when saving health fails'
          : 'Saves digestive health and passes it to the meal assistant',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(700, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = _TargetsRepository()..failSave = failSave;
        final service = _NutritionService();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWithValue('test-user'),
              foodRepositoryProvider.overrideWithValue(_FoodRepository()),
              nutritionTargetsRepositoryProvider.overrideWithValue(repository),
              geminiNutritionServiceProvider.overrideWithValue(service),
              nutritionSummaryProvider.overrideWith(
                (ref) => {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0},
              ),
            ],
            child: MaterialApp(
              home: FoodLoggerScreen(selectedDate: DateTime(2026, 11, 5)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Asistente'));
        await tester.pumpAndSettle();
        expect(find.text('Gastritis'), findsOneWidget);
        final notes = find.widgetWithText(
          TextFormField,
          'El café me causa molestias',
        );
        await tester.enterText(
          notes,
          'Seguir las indicaciones de mi nutricionista',
        );
        await tester.pump();
        await tester.enterText(
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.hintText?.startsWith('Ej: receta') == true,
          ),
          'Planifica mi almuerzo',
        );
        final generate = find.text('Generar sugerencia');
        await tester.ensureVisible(generate);
        await tester.tap(generate);
        await tester.pumpAndSettle();
        if (failSave) {
          expect(service.receivedHealth, isNull);
          expect(
            find.textContaining('No se pudo guardar la información'),
            findsOneWidget,
          );
          expect(find.text('Generar sugerencia'), findsOneWidget);
        } else {
          expect(repository.saved.digestiveHealth.condition, 'Gastritis');
          expect(repository.saved.calories, 2000);
          expect(
            service.receivedHealth?.toJson(),
            repository.saved.digestiveHealth.toJson(),
          );
          expect(
            service.receivedHealth?.dietaryNotes,
            'Seguir las indicaciones de mi nutricionista',
          );
          expect(find.text('Comida de prueba'), findsOneWidget);
        }
      },
    );
  }
}

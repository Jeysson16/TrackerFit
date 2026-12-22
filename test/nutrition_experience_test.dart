import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smart_fit_ai/core/services/app_auth_service.dart';
import 'package:smart_fit_ai/core/services/gemini_nutrition_service.dart';
import 'package:smart_fit_ai/features/gamification/models/gamification_models.dart';
import 'package:smart_fit_ai/features/gamification/presentation/widgets/streak_flame.dart';
import 'package:smart_fit_ai/features/nutrition/models/meal_log.dart';
import 'package:smart_fit_ai/features/nutrition/models/meal_scan_estimate.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/providers/nutrition_provider.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/screens/food_logger_screen.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/screens/nutrition_dashboard.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/widgets/meal_scanner_tab.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/food_repository.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/peruvian_food_catalog.dart';

class _NoFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('The local catalogue must work without Firebase');
}

class _RecordingFoodRepository extends FoodRepository {
  MealLog? saved;
  _RecordingFoodRepository() : super(_NoFirestore());

  @override
  Future<void> logMeal(MealLog log) async => saved = log;
}

class _PhotoService extends GeminiNutritionService {
  Uint8List? receivedPhoto;
  _PhotoService() : super('configured-for-test');

  @override
  Future<Map<String, dynamic>> analyzeMealImage({
    required Uint8List imageBytes,
    required String mimeType,
    String? barcode,
    String? userNotes,
  }) async {
    receivedPhoto = imageBytes;
    return {
      'meal_name': 'Mi plato de arroz con pollo',
      'source': 'photo',
      'nutrition_basis': {'quantity': 1, 'unit': 'serving'},
      'macros_per_basis': {
        'calories': 400,
        'protein': 30,
        'carbs': 40,
        'fat': 10,
      },
      'notes': 'Estimación del plato fotografiado',
    };
  }
}

const _targets = NutritionTargets(
  calories: 2000,
  protein: 150,
  carbs: 200,
  fat: 70,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Official Peruvian catalogue includes common foods and works offline',
    () async {
      final catalog = PeruvianFoodCatalog();
      expect((await catalog.getAll()).length, greaterThan(1000));
      final repo = FoodRepository(_NoFirestore());
      for (final query in [
        'papaya',
        'platano',
        'mandarina',
        'camote',
        'quinua',
        'lentejas',
        'palta',
      ]) {
        expect(await repo.searchFood(query), isNotEmpty, reason: query);
      }
      final banana = await catalog.search('banana');
      expect(
        banana.any((food) => food.productName == 'Plátano de seda'),
        isTrue,
      );
      final pineapple = await catalog.search('piña');
      expect(
        pineapple.any((food) => food.productName.contains('Espinaca')),
        isFalse,
      );
      final featured = await repo.getFeaturedProducts();
      expect(featured.length, 6);
      expect(
        featured.every(
          (food) =>
              food.sourceUrl!.startsWith('https://tablasperuanas.ins.gob.pe/'),
        ),
        isTrue,
      );
      final rice = (await catalog.search('arroz pilado')).first;
      expect(rice.calories, 115);
      expect(rice.proteins100g, 2.4);
    },
  );

  test(
    'Photo and label portions use the detected nutrition basis correctly',
    () {
      final estimate = MealScanEstimate.fromJson({
        'nutrition_basis': {'quantity': 100, 'unit': 'g'},
        'macros_per_basis': {
          'calories': 200,
          'protein': 10,
          'carbs': 30,
          'fat': 5,
        },
      });
      expect(estimate.forQuantity(150)['calories'], 300);
      expect(estimate.forQuantity(150)['protein'], 15);
      expect(() => estimate.forQuantity(0), throwsFormatException);
      expect(() => estimate.forQuantity(double.nan), throwsFormatException);
    },
  );

  testWidgets(
    'Search offers fruit categories and finds Spanish common food names',
    (tester) async {
      await tester.runAsync(() => PeruvianFoodCatalog().getAll());
      await tester.binding.setSurfaceSize(const Size(360, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('test'),
            foodRepositoryProvider.overrideWithValue(
              FoodRepository(_NoFirestore()),
            ),
            dailyLogsProvider.overrideWith((ref) async => []),
            nutritionTargetsProvider.overrideWith((ref) async => _targets),
          ],
          child: MaterialApp(
            home: FoodLoggerScreen(selectedDate: DateTime(2026, 11, 6)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Papaya'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Frutas'));
      await tester.pumpAndSettle();
      final search = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Ej. papaya, plátano, quinua…',
      );
      await tester.enterText(search, 'mandarina');
      await tester.tap(find.byTooltip('Buscar alimentos'));
      await tester.pumpAndSettle();
      expect(find.text('Mandarina'), findsOneWidget);
      expect(find.text('1 alimentos disponibles'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Photo controls stay at the bottom and a photo can be reviewed and saved',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final service = _PhotoService();
      final repo = _RecordingFoodRepository();
      ImageSource? pickedSource;
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a3ioAAAAASUVORK5CYII=',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('test'),
            foodRepositoryProvider.overrideWithValue(repo),
            geminiNutritionServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(title: const Text('Escanear')),
                          body: MealScannerTab(
                            date: DateTime(2026, 11, 6),
                            mealType: MealType.lunch,
                            pickImage: (source) async {
                              pickedSource = source;
                              return XFile.fromData(
                                png,
                                name: 'plato.png',
                                mimeType: 'image/png',
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Abrir foto'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir foto'));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text('Fotografiar comida')).dy,
        greaterThan(550),
      );
      await tester.tap(find.text('Fotografiar comida'));
      await tester.pumpAndSettle();
      expect(pickedSource, ImageSource.camera);
      expect(service.receivedPhoto, isNotEmpty);
      expect(find.text('Registrar esta comida'), findsOneWidget);
      await tester.tap(find.text('Registrar esta comida'));
      await tester.pumpAndSettle();
      expect(repo.saved?.totalCalories, 400);
      expect(repo.saved?.mealType, MealType.lunch);
      expect(find.text('Abrir foto'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Empty dashboard keeps meal slots and first-meal actions visible',
    (tester) async {
      await tester.runAsync(() => PeruvianFoodCatalog().getAll());
      await tester.binding.setSurfaceSize(const Size(360, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('test'),
            foodRepositoryProvider.overrideWithValue(
              FoodRepository(_NoFirestore()),
            ),
            streakProvider.overrideWith(
              (ref) async => const UserStreak(userId: 'test'),
            ),
            dailyLogsProvider.overrideWith((ref) async => []),
            nutritionTargetsProvider.overrideWith((ref) async => _targets),
          ],
          child: const MaterialApp(home: NutritionDashboard()),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Añadir desayuno',
        'Añadir almuerzo',
        'Añadir cena',
        'Añadir snack',
      ]) {
        expect(find.byTooltip(label), findsOneWidget);
      }
      await tester.ensureVisible(
        find.text('Tu día empieza con la primera comida'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fotografiar mi primera comida'), findsOneWidget);
      expect(find.text('Elegir un alimento'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

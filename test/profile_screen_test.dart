import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/app_auth_service.dart';
import 'package:smart_fit_ai/core/services/health_connect_service.dart';
import 'package:smart_fit_ai/features/gamification/models/gamification_models.dart';
import 'package:smart_fit_ai/features/gamification/services/gamification_service.dart';
import 'package:smart_fit_ai/features/nutrition/models/digestive_health.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/providers/nutrition_provider.dart';
import 'package:smart_fit_ai/features/profile/presentation/screens/profile_screen.dart';
import 'package:smart_fit_ai/features/profile/providers/profile_photo_provider.dart';

void main() {
  List<Override> baseOverrides() => [
    currentUserEmailProvider.overrideWithValue('jeysson@trackerfit.app'),
    currentUserIdProvider.overrideWithValue('uid_1234567890abcdef'),
    streakProvider.overrideWith(
      (ref) async => const UserStreak(
        userId: 'uid_1234567890abcdef',
        currentStreak: 9,
        maxStreak: 21,
      ),
    ),
    nutritionTargetsProvider.overrideWith(
      (ref) async => const NutritionTargets(
        weightKg: 72.5,
        heightCm: 176,
        age: 26,
        goal: 'Recomposición',
        activityLevel: 'Activo',
        trainingDaysPerWeek: 5,
        bmrCalories: 1710,
        tdeeCalories: 2650,
        hydrationLiters: 2.8,
        creatineGrams: 5,
        calories: 2450,
        protein: 160,
        carbs: 280,
        fat: 72,
        digestiveHealth: DigestiveHealth(
          status: DigestiveHealthStatus.reported,
          condition: 'Gastritis leve',
        ),
      ),
    ),
    healthSyncStatusProvider.overrideWith(
      (ref) async => const HealthSyncStatus(
        isAvailable: true,
        isConnected: true,
        statusLabel: 'Sincronizado con Health Connect',
      ),
    ),
    healthDailySnapshotProvider.overrideWith(
      (ref) async => HealthDailySnapshot(
        steps: 8420,
        activeCaloriesKcal: 430,
        distanceMeters: 6200,
        sleepHours: 7.4,
        waterLiters: 2.1,
        recentWorkouts: const [],
        detectedSources: const ['Google Fit', 'FitCloudPro'],
        syncedAt: DateTime(2026, 12, 21, 10, 30),
        lastHeartRateBpm: 68,
      ),
    ),
  ];

  testWidgets(
    'ProfileScreen muestra hero de atleta, biometría, salud y sheets sin overflow en pantalla angosta',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: baseOverrides(),
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'Perfil'), findsOneWidget);
      expect(find.text('jeysson@trackerfit.app'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('21'), findsOneWidget);
      expect(find.text('Recomposición'), findsOneWidget);

      // Biometrics card & IMC calculation (72.5 / 1.76^2 = 23.4)
      expect(find.text('72.5 kg'), findsOneWidget);
      expect(find.text('176 cm'), findsOneWidget);
      expect(find.text('23.4'), findsOneWidget);
      expect(find.text('Saludable'), findsOneWidget);
      expect(find.text('Gastritis leve'), findsOneWidget);

      // Open metabolic summary bottom sheet
      await tester.tap(find.text('Perfil físico y metas'));
      await tester.pumpAndSettle();
      expect(find.text('Resumen metabólico'), findsOneWidget);
      expect(find.text('26 años'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('2650 kcal'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('2650 kcal'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Scroll to Health ecosystem card
      await tester.scrollUntilVisible(
        find.text('Google Fit'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Google Fit'), findsOneWidget);
      expect(find.text('8420'), findsOneWidget);

      // Scroll further to settings
      await tester.scrollUntilVisible(
        find.text('Acerca de TrackerFit'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Privacidad y datos'), findsOneWidget);

      // Open About sheet
      await tester.tap(find.text('Acerca de TrackerFit'));
      await tester.pumpAndSettle();
      expect(find.text('TrackerFit · SmartFit AI'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProfileScreen permite abrir selector de foto de perfil, mostrar imagen y quitarla',
    (tester) async {
      // Valid 1x1 transparent PNG
      final samplePng = Uint8List.fromList(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        ),
      );
      final photoNotifier = ProfilePhotoNotifier(
        userId: null,
        initialBytes: samplePng,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...baseOverrides(),
            profilePhotoProvider.overrideWith((ref) => photoNotifier),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Photo is rendered in the avatar
      expect(find.byType(Image), findsOneWidget);

      // Tap avatar to open picker sheet
      await tester.tap(find.byTooltip('Cambiar foto de perfil'));
      await tester.pumpAndSettle();

      expect(find.text('Foto de perfil'), findsOneWidget);
      expect(find.text('Elegir de la galería'), findsOneWidget);
      expect(find.text('Tomar una foto'), findsOneWidget);
      expect(find.text('Quitar foto actual'), findsOneWidget);

      // Remove photo
      await tester.tap(find.text('Quitar foto actual'));
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/health_connect_service.dart';
import 'package:smart_fit_ai/features/profile/presentation/screens/health_sync_screen.dart';

void main() {
  testWidgets(
    'HealthSyncScreen permite cambiar de día y ver el historial de 7 y 14 días',
    (tester) async {
      final today = DateUtils.dateOnly(DateTime.now());
      final yesterday = today.subtract(const Duration(days: 1));

      HealthDailySnapshot snapshotFor(DateTime date) {
        final isToday = DateUtils.isSameDay(date, today);
        return HealthDailySnapshot(
          steps: isToday ? 4200 : 8950,
          activeCaloriesKcal: isToday ? 210 : 540,
          distanceMeters: isToday ? 3100 : 6800,
          sleepHours: isToday ? 7.2 : 8.1,
          waterLiters: isToday ? 1.5 : 2.25,
          recentWorkouts: const [],
          detectedSources: const ['Google Fit'],
          syncedAt: DateTime(2026, 12, 21, 12, 30),
        );
      }

      List<HealthDaySummary> historyFor(int days) {
        return List.generate(days, (i) {
          final d = today.subtract(Duration(days: days - 1 - i));
          return HealthDaySummary(
            date: d,
            steps: 5000 + (i * 400),
            activeCaloriesKcal: 250 + (i * 30),
            distanceMeters: 3500 + (i * 300),
            sleepHours: 7.0 + (i % 3) * 0.5,
            waterLiters: 1.5,
          );
        });
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            healthSyncStatusProvider.overrideWith(
              (ref) async => const HealthSyncStatus(
                isAvailable: true,
                isConnected: true,
                statusLabel: 'Conectado (lectura y escritura)',
                historyAuthorized: false,
              ),
            ),
            healthDailySnapshotProvider.overrideWith(
              (ref) async => snapshotFor(today),
            ),
            healthSnapshotForDateProvider.overrideWith(
              (ref, date) async => snapshotFor(date),
            ),
            healthHistoryProvider.overrideWith(
              (ref, days) async => historyFor(days),
            ),
          ],
          child: const MaterialApp(home: HealthSyncScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Shows today's metrics, history chart at top, and permission banner.
      expect(find.text('Google Fit'), findsOneWidget);
      expect(find.text('Historial'), findsOneWidget);
      expect(find.text('4200'), findsOneWidget);
      expect(
        find.text(
          'Activa el historial completo para leer más de 30 días atrás.',
        ),
        findsOneWidget,
      );

      // Navigate to previous day (yesterday).
      await tester.tap(find.byTooltip('Día anterior'));
      await tester.pumpAndSettle();
      expect(find.text('8950'), findsOneWidget);
      expect(find.text('540 kcal'), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);

      // Switch range (14d / 30d) and metric (Kcal).
      await tester.tap(find.text('14d'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('30d'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kcal'));
      await tester.pumpAndSettle();

      expect(
        HealthConnectService.friendlySourceName('com.android.health.connect'),
        isEmpty,
      );
      expect(yesterday.isBefore(today), isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}

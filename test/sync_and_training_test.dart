import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:smart_fit_ai/core/services/local_storage_service.dart';
import 'package:smart_fit_ai/core/services/sync_controller.dart';
import 'package:smart_fit_ai/features/training/models/training_cycle_plan.dart';
import 'package:smart_fit_ai/features/training/models/workout_session_model.dart';
import 'package:smart_fit_ai/features/training/services/periodization_service.dart';
import 'package:smart_fit_ai/features/training/services/training_progress_service.dart';

class _UnusedFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PeriodizationService implements PeriodizationService {
  int progressUpdates = 0;

  @override
  Future<TrainingCyclePlan?> updatePlanProgressFromWorkout(
    WorkoutSessionModel workout, {
    double completionRate = 1,
    bool achievedPr = false,
    double recentAverageCompletionRate = 1,
    double recentPrRate = 0,
    double recentVolumeTrend = 0,
    double fatigueRiskScore = 0,
    String? recommendation,
    String? userId,
  }) async {
    progressUpdates++;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory directory;
  final storage = LocalStorageService();
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('trackerfit-tests-');
    Hive.init(directory.path);
    for (final name in [
      LocalStorageService.syncQueueBoxName,
      LocalStorageService.workoutSummaryBoxName,
      LocalStorageService.personalRecordBoxName,
    ]) {
      await Hive.openBox(name);
    }
  });
  tearDown(() async {
    await Hive.close();
    if (directory.absolute.path.startsWith(
      '${Directory.systemTemp.absolute.path}${Platform.pathSeparator}trackerfit-tests-',
    )) {
      await directory.delete(recursive: true);
    }
  });

  test(
    'Successful uploads are removed while failed uploads stay queued',
    () async {
      await storage.enqueueDocument('test', 'ok', {'user_id': 'u'});
      await storage.enqueueDocument('test', 'retry', {'user_id': 'u'});
      var offline = true;
      final controller = SyncController(
        storage,
        _UnusedFirestore(),
        uploader: (item) async {
          if (item['id'] == 'retry' && offline) throw StateError('Offline');
        },
      );
      await controller.syncPendingData();
      expect(storage.getSyncEntries().length, 1);
      expect(storage.getSyncEntries().values.single['id'], 'retry');
      offline = false;
      await controller.syncPendingData();
      expect(storage.getSyncEntries(), isEmpty);
    },
  );

  test(
    'An edit made during upload is preserved for the next attempt',
    () async {
      await storage.enqueueDocument('test', 'edited', {'value': 1});
      final started = Completer<void>();
      final finish = Completer<void>();
      final controller = SyncController(
        storage,
        _UnusedFirestore(),
        uploader: (_) async {
          started.complete();
          await finish.future;
        },
      );
      final uploading = controller.syncPendingData();
      await started.future;
      await storage.enqueueDocument('test', 'edited', {'value': 2});
      finish.complete();
      await uploading;
      expect(storage.getSyncEntries().length, 1);
      expect(
        (storage.getSyncEntries().values.single['data'] as Map)['value'],
        2,
      );
    },
  );

  for (final completed in [true, false]) {
    test(
      completed
          ? 'Training totals include only completed sets'
          : 'An empty session does not advance a plan or award records',
      () async {
        final periodization = _PeriodizationService();
        final service = TrainingProgressService(
          _UnusedFirestore(),
          storage,
          periodization,
        );
        final workout = WorkoutSessionModel(
          id: 'w',
          localId: 'local-w',
          userId: 'u',
          routineId: 'r',
          startTime: DateTime(2026, 11, 5, 12),
          endTime: DateTime(2026, 11, 5, 13),
          exercises: [
            ExerciseLogModel(
              id: 'e',
              exerciseId: 'squat',
              sets: [
                SetLogModel(
                  setOrder: 1,
                  weightKg: 20,
                  reps: 10,
                  isCompleted: completed,
                ),
                SetLogModel(
                  setOrder: 2,
                  weightKg: 40,
                  reps: 5,
                  isCompleted: completed,
                ),
                const SetLogModel(
                  setOrder: 3,
                  weightKg: 100,
                  reps: 100,
                  isCompleted: false,
                ),
              ],
            ),
          ],
        );
        final result = await service.recordCompletedWorkout(workout);
        expect(result.summary.completedSets, completed ? 2 : 0);
        expect(result.summary.totalVolume, completed ? 400 : 0);
        expect(
          result.summary.completionRate,
          completed ? closeTo(2 / 3, 0.0001) : 0,
        );
        expect(service.getPersonalRecords().length, completed ? 1 : 0);
        expect(periodization.progressUpdates, completed ? 1 : 0);
        expect(storage.getSyncEntries().length, completed ? 2 : 1);
      },
    );
  }
}

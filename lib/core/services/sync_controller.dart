import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_storage_service.dart';
import '../utils/json_compat.dart';

final syncControllerProvider = Provider((ref) {
  final controller = SyncController(
    ref.read(localStorageProvider),
    FirebaseFirestore.instance,
  );
  ref.onDispose(controller.dispose);
  unawaited(controller.init());
  return controller;
});

class SyncController {
  final LocalStorageService _localStorage;
  final FirebaseFirestore _firestore;
  final Future<void> Function(Map<String, dynamic>)? uploader;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _retryTimer;
  bool _syncing = false;

  SyncController(this._localStorage, this._firestore, {this.uploader});

  Future<void> init() async {
    _subscription ??= Connectivity().onConnectivityChanged.listen((result) {
      if (!result.contains(ConnectivityResult.none)) {
        unawaited(syncPendingData());
      }
    });
    _retryTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(syncPendingData());
    });
    await syncPendingData();
  }

  void dispose() {
    _subscription?.cancel();
    _retryTimer?.cancel();
  }

  Future<void> syncPendingData() async {
    if (_syncing) return;
    _syncing = true;
    try {
      final entries = _localStorage.getSyncEntries();
      for (final entry in entries.entries) {
        try {
          await (uploader?.call(entry.value) ?? _upload(entry.value)).timeout(
            const Duration(seconds: 15),
          );
          await _localStorage.acknowledgeSyncEntry(
            entry.key,
            (entry.value['revision'] ?? entry.value['timestamp']) as String?,
          );
        } catch (_) {
          debugPrint('Sincronización pendiente: ${entry.value['type']}');
        }
      }
    } finally {
      _syncing = false;
    }
  }

  Future<void> _upload(Map<String, dynamic> item) async {
    if (item['type'] == 'document') {
      await _firestore
          .collection(item['collection'] as String)
          .doc(item['id'] as String)
          .set(
            Map<String, dynamic>.from(item['data'] as Map),
            SetOptions(merge: true),
          );
      return;
    }
    if (item['type'] != 'workout') {
      throw StateError('Tipo de sincronización desconocido.');
    }
    final workout = _localStorage.getAllWorkouts().firstWhere(
      (workout) => workout.localId == item['id'],
    );
    final doc = _firestore
        .collection('workout_sessions')
        .doc(item['id'] as String);
    await doc.set({
      ...toJsonCompatibleMap(workout.toJson()),
      'synced_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _localStorage.saveWorkout(
      workout.copyWith(id: doc.id, syncedAt: DateTime.now()),
    );
  }
}

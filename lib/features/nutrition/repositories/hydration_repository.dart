import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../core/services/health_connect_service.dart';
import '../../../core/services/local_storage_service.dart';

final hydrationRepositoryProvider = Provider((ref) => HydrationRepository());

class HydrationRepository {
  static const _collection = 'user_hydration_logs';
  static final Map<String, int> _memoryFallback = {};

  static String dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _storageKey(String userId, DateTime date) =>
      'hydration:$userId:${dateKey(date)}';

  String _docId(String userId, DateTime date) => '${userId}_${dateKey(date)}';

  int _readLocalMl(String key) {
    if (Hive.isBoxOpen(LocalStorageService.userProfileBoxName)) {
      final raw = Hive.box(LocalStorageService.userProfileBoxName).get(key);
      if (raw is int) return raw;
      if (raw is num) return raw.round();
      if (raw is Map && raw['ml'] is num) return (raw['ml'] as num).round();
    }
    return _memoryFallback[key] ?? 0;
  }

  Future<void> _writeLocalMl(String key, int ml) async {
    _memoryFallback[key] = ml;
    if (Hive.isBoxOpen(LocalStorageService.userProfileBoxName)) {
      await Hive.box(LocalStorageService.userProfileBoxName).put(key, ml);
    }
  }

  Future<int> getDailyMl(String userId, DateTime date) async {
    if (userId.isEmpty) return 0;
    final key = _storageKey(userId, date);
    final localMl = _readLocalMl(key);

    try {
      if (Firebase.apps.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection(_collection)
            .doc(_docId(userId, date))
            .get()
            .timeout(const Duration(seconds: 4));
        if (doc.exists) {
          final remoteMl = (doc.data()?['ml'] as num?)?.round();
          if (remoteMl != null && remoteMl >= 0 && remoteMl != localMl) {
            final best = remoteMl > localMl ? remoteMl : localMl;
            await _writeLocalMl(key, best);
            return best;
          }
        }
      }
    } catch (_) {}

    return localMl;
  }

  Future<int> addWaterMl({
    required String userId,
    required DateTime date,
    required int deltaMl,
  }) async {
    if (userId.isEmpty || deltaMl == 0) return 0;
    final key = _storageKey(userId, date);
    final current = _readLocalMl(key);
    final next = (current + deltaMl).clamp(0, 15000);
    await _writeLocalMl(key, next);
    _persistRemote(userId, date, next);

    if (deltaMl > 0) {
      final now = DateTime.now();
      final isToday =
          date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
      final timestamp = isToday
          ? now
          : DateTime(date.year, date.month, date.day, 12, 0);
      unawaited(
        HealthConnectService().saveWater(
          liters: deltaMl / 1000.0,
          timestamp: timestamp,
        ),
      );
    }

    return next;
  }

  Future<int> setWaterMl({
    required String userId,
    required DateTime date,
    required int totalMl,
  }) async {
    if (userId.isEmpty) return 0;
    final safe = totalMl.clamp(0, 15000);
    final key = _storageKey(userId, date);
    final previous = _readLocalMl(key);
    await _writeLocalMl(key, safe);
    _persistRemote(userId, date, safe);

    final diff = safe - previous;
    if (diff > 0) {
      unawaited(HealthConnectService().saveWater(liters: diff / 1000.0));
    }
    return safe;
  }

  void _persistRemote(String userId, DateTime date, int ml) {
    unawaited(() async {
      try {
        if (Firebase.apps.isEmpty) return;
        await FirebaseFirestore.instance
            .collection(_collection)
            .doc(_docId(userId, date))
            .set({
              'user_id': userId,
              'date': dateKey(date),
              'ml': ml,
              'updated_at': DateTime.now().toIso8601String(),
            }, SetOptions(merge: true));
      } catch (_) {}
    }());
  }
}

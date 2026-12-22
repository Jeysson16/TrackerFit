import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/nutrition_targets.dart';

final nutritionTargetsRepositoryProvider = Provider(
  (ref) => NutritionTargetsRepository(FirebaseFirestore.instance),
);

class NutritionTargetsRepository {
  static const _usersCollection = 'users';
  static const _targetsKey = 'nutrition_targets';

  final FirebaseFirestore _firestore;

  NutritionTargetsRepository(this._firestore);

  Future<NutritionTargets> getOrCreate(String userId) async {
    final docRef = _firestore.collection(_usersCollection).doc(userId);
    final snap = await docRef.get();
    final data = snap.data();
    if (data != null && data[_targetsKey] is Map<String, dynamic>) {
      return NutritionTargets.fromJson(
        Map<String, dynamic>.from(data[_targetsKey] as Map),
      );
    }

    const defaults = NutritionTargets(
      calories: 2000,
      protein: 150,
      carbs: 200,
      fat: 70,
    );
    await docRef.set({_targetsKey: defaults.toJson()}, SetOptions(merge: true));
    return defaults;
  }

  Future<void> upsert(String userId, NutritionTargets targets) async {
    if (userId.isEmpty ||
        !targets.calories.isFinite ||
        targets.calories <= 0 ||
        [
          targets.protein,
          targets.carbs,
          targets.fat,
        ].any((value) => !value.isFinite || value < 0) ||
        !targets.digestiveHealth.isValid) {
      throw ArgumentError(
        'Revisa las metas y la información digestiva antes de guardar.',
      );
    }
    final docRef = _firestore.collection(_usersCollection).doc(userId);
    await docRef.set({_targetsKey: targets.toJson()}, SetOptions(merge: true));
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/local_storage_service.dart';
import '../models/nutrition_consultation.dart';

final nutritionConsultationRepositoryProvider = Provider(
  (ref) => NutritionConsultationRepository(
    FirebaseFirestore.instance,
    ref.read(localStorageProvider),
  ),
);

class NutritionConsultationRepository {
  final FirebaseFirestore _firestore;
  final LocalStorageService _localStorage;

  NutritionConsultationRepository(this._firestore, this._localStorage);

  Future<List<NutritionMessage>> load(String userId) async {
    final local = _localStorage
        .getAllJson(LocalStorageService.nutritionConsultationBoxName)
        .where((json) => json['user_id'] == userId)
        .firstOrNull;
    final byId = <String, NutritionMessage>{};
    void addMessages(Map<String, dynamic>? data) {
      for (final item in data?['messages'] as List? ?? []) {
        final message = NutritionMessage.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
        byId[message.id] = message;
      }
    }

    addMessages(local);
    try {
      final remote = await _firestore
          .collection('nutrition_consultations')
          .doc(userId)
          .get()
          .timeout(const Duration(seconds: 5));
      addMessages(remote.data());
    } catch (_) {
    }
    final messages = byId.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return messages
        .skip(messages.length > 40 ? messages.length - 40 : 0)
        .toList();
  }

  Future<void> save(String userId, List<NutritionMessage> messages) async {
    final data = {
      'user_id': userId,
      'messages': messages
          .skip(messages.length > 40 ? messages.length - 40 : 0)
          .map((message) => message.toJson())
          .toList(),
      'updated_at': DateTime.now().toIso8601String(),
    };
    await _localStorage.putJson(
      LocalStorageService.nutritionConsultationBoxName,
      userId,
      data,
    );
    await _localStorage.enqueueDocument(
      'nutrition_consultations',
      userId,
      data,
    );
  }
}

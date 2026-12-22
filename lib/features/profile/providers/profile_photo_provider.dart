import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/app_auth_service.dart';
import '../../../core/services/local_storage_service.dart';

final profilePhotoProvider =
    StateNotifierProvider<ProfilePhotoNotifier, Uint8List?>((ref) {
      final userId = ref.watch(currentUserIdProvider);
      return ProfilePhotoNotifier(userId: userId);
    });

class ProfilePhotoNotifier extends StateNotifier<Uint8List?> {
  ProfilePhotoNotifier({
    required this.userId,
    ImagePicker? picker,
    Uint8List? initialBytes,
  }) : _picker = picker ?? ImagePicker(),
       super(initialBytes ?? _readLocalBytes(userId)) {
    if (state == null && userId != null && userId!.isNotEmpty) {
      _hydrateFromCloud();
    }
  }

  static const _avatarKeyPrefix = 'avatar_base64_';
  static const _defaultAvatarKey = 'avatar_base64_default';
  static const _maxCloudBase64Chars = 280000;

  final String? userId;
  final ImagePicker _picker;

  static String _storageKey(String? uid) =>
      (uid == null || uid.isEmpty) ? _defaultAvatarKey : '$_avatarKeyPrefix$uid';

  static Uint8List? _readLocalBytes(String? uid) {
    try {
      if (!Hive.isBoxOpen(LocalStorageService.userProfileBoxName)) {
        return null;
      }
      final box = Hive.box(LocalStorageService.userProfileBoxName);
      final encoded =
          box.get(_storageKey(uid)) ?? box.get(_defaultAvatarKey);
      if (encoded is String && encoded.isNotEmpty) {
        return base64Decode(encoded);
      }
    } catch (error) {
      debugPrint('Error leyendo foto de perfil local: $error');
    }
    return null;
  }

  Future<void> _hydrateFromCloud() async {
    final uid = userId;
    if (uid == null || uid.isEmpty || Firebase.apps.isEmpty) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final encoded = doc.data()?['avatar_base64'];
      if (encoded is String && encoded.isNotEmpty && mounted) {
        final decoded = base64Decode(encoded);
        state = decoded;
        await _saveLocal(encoded);
      }
    } catch (error) {
      debugPrint('Error hidratando foto de perfil desde Firebase: $error');
    }
  }

  Future<bool> pickPhoto(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 82,
    );
    if (picked == null) return false;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return false;
    await setPhotoBytes(bytes);
    return true;
  }

  Future<void> setPhotoBytes(Uint8List bytes) async {
    state = bytes;
    final encoded = base64Encode(bytes);
    await _saveLocal(encoded);
    await _syncCloud(encoded);
  }

  Future<void> removePhoto() async {
    state = null;
    try {
      if (Hive.isBoxOpen(LocalStorageService.userProfileBoxName)) {
        final box = Hive.box(LocalStorageService.userProfileBoxName);
        await box.delete(_storageKey(userId));
        await box.delete(_defaultAvatarKey);
      }
    } catch (error) {
      debugPrint('Error eliminando foto de perfil local: $error');
    }
    await _syncCloud(null);
  }

  Future<void> _saveLocal(String encoded) async {
    try {
      if (!Hive.isBoxOpen(LocalStorageService.userProfileBoxName)) return;
      final box = Hive.box(LocalStorageService.userProfileBoxName);
      await box.put(_storageKey(userId), encoded);
      await box.put(_defaultAvatarKey, encoded);
    } catch (error) {
      debugPrint('Error guardando foto de perfil local: $error');
    }
  }

  Future<void> _syncCloud(String? encoded) async {
    final uid = userId;
    if (uid == null || uid.isEmpty || Firebase.apps.isEmpty) return;
    if (encoded != null && encoded.length > _maxCloudBase64Chars) {
      return;
    }
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'avatar_base64': encoded ?? FieldValue.delete(),
        'updated_at': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (error) {
      debugPrint('Error sincronizando foto de perfil: $error');
    }
  }
}

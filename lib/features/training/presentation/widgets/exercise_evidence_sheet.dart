import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/gemini_training_service.dart';
import '../../../../core/services/local_storage_service.dart';

class ExerciseEvidenceRecord {
  const ExerciseEvidenceRecord({
    required this.id,
    required this.sessionId,
    required this.exerciseId,
    required this.exerciseName,
    this.setIndex,
    required this.mediaPath,
    required this.mediaType, // 'video' | 'photo' | 'counter'
    required this.createdAt,
    this.verified = false,
    this.countedReps,
    this.formScore,
    this.verdict,
    this.corrections = const [],
  });

  final String id;
  final String sessionId;
  final String exerciseId;
  final String exerciseName;
  final int? setIndex;
  final String mediaPath;
  final String mediaType;
  final DateTime createdAt;
  final bool verified;
  final int? countedReps;
  final double? formScore;
  final String? verdict;
  final List<String> corrections;

  Map<String, dynamic> toJson() => {
    'id': id,
    'session_id': sessionId,
    'exercise_id': exerciseId,
    'exercise_name': exerciseName,
    'set_index': setIndex,
    'media_path': mediaPath,
    'media_type': mediaType,
    'created_at': createdAt.toIso8601String(),
    'verified': verified,
    'counted_reps': countedReps,
    'form_score': formScore,
    'verdict': verdict,
    'corrections': corrections,
  };

  factory ExerciseEvidenceRecord.fromJson(Map<String, dynamic> json) {
    return ExerciseEvidenceRecord(
      id: (json['id'] as String?) ?? '',
      sessionId: (json['session_id'] as String?) ?? '',
      exerciseId: (json['exercise_id'] as String?) ?? '',
      exerciseName: (json['exercise_name'] as String?) ?? 'Ejercicio',
      setIndex: (json['set_index'] as num?)?.toInt(),
      mediaPath: (json['media_path'] as String?) ?? '',
      mediaType: (json['media_type'] as String?) ?? 'photo',
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '') ??
          DateTime.now(),
      verified: json['verified'] == true,
      countedReps: (json['counted_reps'] as num?)?.toInt(),
      formScore: (json['form_score'] as num?)?.toDouble(),
      verdict: json['verdict'] as String?,
      corrections: (json['corrections'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class EvidenceSheetResult {
  const EvidenceSheetResult({
    this.appliedReps,
    this.evidenceRecord,
  });

  final int? appliedReps;
  final ExerciseEvidenceRecord? evidenceRecord;
}

Future<EvidenceSheetResult?> showExerciseEvidenceSheet(
  BuildContext context, {
  required String sessionId,
  required String exerciseId,
  required String exerciseName,
  int? setIndex,
  int? targetReps,
  String? variation,
}) {
  return showModalBottomSheet<EvidenceSheetResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ExerciseEvidenceSheet(
      sessionId: sessionId,
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      setIndex: setIndex,
      targetReps: targetReps,
      variation: variation,
    ),
  );
}

class _ExerciseEvidenceSheet extends ConsumerStatefulWidget {
  const _ExerciseEvidenceSheet({
    required this.sessionId,
    required this.exerciseId,
    required this.exerciseName,
    this.setIndex,
    this.targetReps,
    this.variation,
  });

  final String sessionId;
  final String exerciseId;
  final String exerciseName;
  final int? setIndex;
  final int? targetReps;
  final String? variation;

  @override
  ConsumerState<_ExerciseEvidenceSheet> createState() =>
      _ExerciseEvidenceSheetState();
}

class _ExerciseEvidenceSheetState
    extends ConsumerState<_ExerciseEvidenceSheet> {
  static const _heroDark = Color(0xFF19152B);
  static const _accentPurple = Color(0xFF5B48B8);

  final _picker = ImagePicker();
  int _liveCounter = 0;
  bool _analyzing = false;
  String? _statusMessage;
  ExerciseEvidenceRecord? _latestRecord;
  List<ExerciseEvidenceRecord> _existing = const [];

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  void _loadExisting() {
    final all = ref.read(localStorageProvider).getAllExerciseEvidence();
    final filtered = all
        .map(ExerciseEvidenceRecord.fromJson)
        .where(
          (r) =>
              r.exerciseId == widget.exerciseId &&
              (widget.setIndex == null || r.setIndex == widget.setIndex),
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    setState(() => _existing = filtered);
  }

  Future<void> _captureEvidence({
    required bool isVideo,
    required ImageSource source,
  }) async {
    try {
      final XFile? file = isVideo
          ? await _picker.pickVideo(
              source: source,
              maxDuration: const Duration(seconds: 60),
            )
          : await _picker.pickImage(
              source: source,
              imageQuality: 80,
              maxWidth: 1280,
            );
      if (file == null || !mounted) return;

      setState(() {
        _analyzing = true;
        _statusMessage = isVideo
            ? 'Analizando video, contando repeticiones y verificando técnica...'
            : 'Verificando postura y técnica con IA...';
      });

      final bytes = await file.readAsBytes();
      final mimeType = isVideo ? 'video/mp4' : 'image/jpeg';

      Map<String, dynamic> aiResult;
      if (bytes.lengthInBytes > 18 * 1024 * 1024) {
        aiResult = {
          'error':
              'Video guardado localmente (supera 18 MB para análisis automático; graba clips de hasta 30-45 s para conteo IA).',
        };
      } else {
        aiResult = await ref
            .read(geminiTrainingCoachProvider)
            .verifyExerciseEvidence(
              mediaBytes: bytes,
              mimeType: mimeType,
              exerciseName: widget.exerciseName,
              targetReps: widget.targetReps,
              variation: widget.variation,
            );
      }

      final hasAiError = aiResult.containsKey('error');
      final counted = (aiResult['counted_reps'] as num?)?.toInt();
      final score = (aiResult['form_score'] as num?)?.toDouble();
      final verified = !hasAiError && aiResult['verified'] == true;
      final verdict = hasAiError
          ? (aiResult['error'] as String)
          : (aiResult['posture_verdict'] as String?) ??
                (aiResult['summary'] as String?) ??
                'Evidencia registrada.';
      final corrections = (aiResult['corrections'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();

      final record = ExerciseEvidenceRecord(
        id: 'ev_${const Uuid().v4()}',
        sessionId: widget.sessionId,
        exerciseId: widget.exerciseId,
        exerciseName: widget.exerciseName,
        setIndex: widget.setIndex,
        mediaPath: file.path,
        mediaType: isVideo ? 'video' : 'photo',
        createdAt: DateTime.now(),
        verified: verified,
        countedReps: counted,
        formScore: score,
        verdict: verdict,
        corrections: corrections,
      );

      await ref
          .read(localStorageProvider)
          .saveExerciseEvidence(record.id, record.toJson());

      if (!mounted) return;
      setState(() {
        _analyzing = false;
        _statusMessage = null;
        _latestRecord = record;
        if (counted != null && counted > 0) {
          _liveCounter = counted;
        }
      });
      _loadExisting();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _analyzing = false;
        _statusMessage = 'No se pudo abrir la cámara/galería: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final setLabel = widget.setIndex != null
        ? ' · Serie ${widget.setIndex! + 1}'
        : '';

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Evidencia y Contador$setLabel',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: _heroDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.exerciseName}${widget.variation != null && widget.variation!.isNotEmpty ? ' · ${widget.variation}' : ''}',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _captureButton(
                    icon: Icons.videocam_rounded,
                    label: 'Grabar video',
                    subtitle: 'Cuenta reps IA',
                    bg: const Color(0xFFEDE9FE),
                    fg: _accentPurple,
                    onTap: _analyzing
                        ? null
                        : () => _captureEvidence(
                            isVideo: true,
                            source: ImageSource.camera,
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _captureButton(
                    icon: Icons.video_library_rounded,
                    label: 'Subir video',
                    subtitle: 'Desde galería',
                    bg: const Color(0xFFE0F2FE),
                    fg: const Color(0xFF0369A1),
                    onTap: _analyzing
                        ? null
                        : () => _captureEvidence(
                            isVideo: true,
                            source: ImageSource.gallery,
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _captureButton(
                    icon: Icons.camera_alt_rounded,
                    label: 'Foto técnica',
                    subtitle: 'Verifica forma',
                    bg: const Color(0xFFECFDF5),
                    fg: const Color(0xFF15803D),
                    onTap: _analyzing
                        ? null
                        : () => _captureEvidence(
                            isVideo: false,
                            source: ImageSource.camera,
                          ),
                  ),
                ),
              ],
            ),

            if (_analyzing) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F3FA),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _statusMessage ?? 'Analizando evidencia...',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 12),
              ),
            ],

            if (_latestRecord != null) ...[
              const SizedBox(height: 14),
              _buildVerificationCard(_latestRecord!),
            ],

            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F7FC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE7E4F3)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.touch_app_rounded,
                        size: 18,
                        color: _accentPurple,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Contador táctil por repetición',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: _heroDark,
                          ),
                        ),
                      ),
                      if (_liveCounter > 0)
                        TextButton(
                          onPressed: () => setState(() => _liveCounter = 0),
                          child: const Text('Reiniciar'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: _liveCounter > 0
                            ? () {
                                HapticFeedback.lightImpact();
                                setState(() => _liveCounter--);
                              }
                            : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      const SizedBox(width: 18),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          setState(() => _liveCounter++);
                        },
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            color: _accentPurple,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _accentPurple.withValues(alpha: 0.30),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$_liveCounter',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                '+1 REP',
                                style: TextStyle(
                                  color: Color(0xFFCFC6FF),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      IconButton.filledTonal(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          setState(() => _liveCounter++);
                        },
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _heroDark,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _liveCounter > 0 || _latestRecord != null
                          ? () => Navigator.pop(
                              context,
                              EvidenceSheetResult(
                                appliedReps: _liveCounter > 0
                                    ? _liveCounter
                                    : _latestRecord?.countedReps,
                                evidenceRecord: _latestRecord,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        _liveCounter > 0
                            ? 'Aplicar $_liveCounter reps a la serie'
                            : 'Guardar evidencia',
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_existing.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Evidencias guardadas (${_existing.length})',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _heroDark,
                ),
              ),
              const SizedBox(height: 8),
              ..._existing.take(4).map(_buildHistoryTile),
            ],
          ],
        ),
      ),
    );
  }

  Widget _captureButton({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color bg,
    required Color fg,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
            children: [
              Icon(icon, color: fg, size: 24),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg.withValues(alpha: 0.78),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerificationCard(ExerciseEvidenceRecord record) {
    final bg = record.verified
        ? const Color(0xFFECFDF5)
        : const Color(0xFFFFFBEB);
    final border = record.verified
        ? const Color(0xFFA7F3D0)
        : const Color(0xFFFDE68A);
    final accent = record.verified
        ? const Color(0xFF15803D)
        : const Color(0xFFB45309);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                record.verified
                    ? Icons.verified_rounded
                    : Icons.info_outline_rounded,
                color: accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  record.verified
                      ? 'Evidencia verificada por IA'
                      : 'Evidencia guardada',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: accent,
                  ),
                ),
              ),
              if (record.formScore != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Técnica ${record.formScore!.toStringAsFixed(1)}/10',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
            ],
          ),
          if (record.countedReps != null) ...[
            const SizedBox(height: 8),
            Text(
              '${record.countedReps} repeticiones válidas detectadas',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: _heroDark,
              ),
            ),
          ],
          if (record.verdict != null && record.verdict!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              record.verdict!,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade800,
                height: 1.35,
              ),
            ),
          ],
          if (record.corrections.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...record.corrections.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.arrow_right_rounded, size: 18, color: accent),
                    Expanded(
                      child: Text(c, style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryTile(ExerciseEvidenceRecord record) {
    final hasFile =
        !kIsWeb &&
        record.mediaPath.isNotEmpty &&
        File(record.mediaPath).existsSync();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7E4F3)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 44,
              height: 44,
              color: const Color(0xFFEDE9FE),
              child: record.mediaType == 'photo' && hasFile
                  ? Image.file(File(record.mediaPath), fit: BoxFit.cover)
                  : Icon(
                      record.mediaType == 'video'
                          ? Icons.videocam_rounded
                          : Icons.photo_camera_rounded,
                      color: _accentPurple,
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (record.setIndex != null) 'Serie ${record.setIndex! + 1}',
                    if (record.countedReps != null)
                      '${record.countedReps} reps',
                    if (record.formScore != null)
                      'Técnica ${record.formScore!.toStringAsFixed(1)}/10',
                  ].where((s) => s.isNotEmpty).join(' · ').isEmpty
                      ? 'Evidencia (${record.mediaType})'
                      : [
                          if (record.setIndex != null)
                            'Serie ${record.setIndex! + 1}',
                          if (record.countedReps != null)
                            '${record.countedReps} reps',
                          if (record.formScore != null)
                            'Técnica ${record.formScore!.toStringAsFixed(1)}/10',
                        ].join(' · '),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                if (record.verdict != null)
                  Text(
                    record.verdict!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
              ],
            ),
          ),
          Icon(
            record.verified ? Icons.verified_rounded : Icons.check_circle,
            size: 18,
            color: record.verified
                ? const Color(0xFF16A34A)
                : Colors.grey.shade400,
          ),
        ],
      ),
    );
  }
}

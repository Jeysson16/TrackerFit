import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/services/health_connect_service.dart';
import '../../../gamification/models/gamification_models.dart';
import '../../../nutrition/models/digestive_health.dart';
import '../../../nutrition/models/nutrition_targets.dart';

class ProfilePalette {
  static const canvas = Color(0xFFF5F7F2);
  static const ink = Color(0xFF172324);
  static const inkSoft = Color(0xFF51605A);
  static const border = Color(0xFFE0E5DC);

  static const deepGreen = Color(0xFF123C32);
  static const mint = Color(0xFFB2E9AA);
  static const mintSoft = Color(0xFFE6F3E9);

  static const deepPlum = Color(0xFF222038);
  static const indigo = Color(0xFF5B48B8);
  static const lavender = Color(0xFFBEB7FF);
  static const lavenderSoft = Color(0xFFF0EEFC);

  static const amber = Color(0xFFE58A2B);
  static const amberSoft = Color(0xFFFFF4E5);
  static const emerald = Color(0xFF1F9D6D);
  static const coral = Color(0xFFD9483B);
}

class ProfileTrainingStats {
  const ProfileTrainingStats({
    required this.totalSessions,
    required this.personalRecords,
    required this.sessionsThisWeek,
  });

  final int totalSessions;
  final int personalRecords;
  final int sessionsThisWeek;
}

class ProfileHeroCard extends StatelessWidget {
  const ProfileHeroCard({
    super.key,
    required this.displayName,
    required this.email,
    required this.userId,
    required this.isOnline,
    required this.streak,
    required this.streakLoading,
    required this.streakHasError,
    required this.trainingStats,
    required this.goalLabel,
    required this.onCopyUid,
    required this.onRevalidate,
    this.avatarBytes,
    this.onTapAvatar,
  });

  final String displayName;
  final String email;
  final String? userId;
  final bool isOnline;
  final UserStreak? streak;
  final bool streakLoading;
  final bool streakHasError;
  final ProfileTrainingStats trainingStats;
  final String? goalLabel;
  final VoidCallback onCopyUid;
  final VoidCallback onRevalidate;
  final Uint8List? avatarBytes;
  final VoidCallback? onTapAvatar;

  String get _initials {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return 'TF';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, math.min(2, parts.first.length)).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  double get _momentumProgress {
    final current = streak?.currentStreak ?? 0;
    final best = math.max(streak?.maxStreak ?? 7, 7);
    return (current / best).clamp(0.12, 1.0);
  }

  int get _athleteLevel {
    final score =
        (trainingStats.totalSessions * 2) +
        (streak?.maxStreak ?? 0) +
        trainingStats.personalRecords;
    return math.max(1, (score ~/ 5) + 1);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AvatarRingBadge(
                initials: _initials,
                progress: _momentumProgress,
                isOnline: isOnline,
                avatarBytes: avatarBytes,
                onTap: onTapAvatar,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ProfilePalette.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        height: 1.08,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ProfilePalette.inkSoft,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _HeroBadge(
                          label: 'Nivel $_athleteLevel',
                          bg: ProfilePalette.mintSoft,
                          fg: ProfilePalette.deepGreen,
                          icon: Icons.bolt_rounded,
                        ),
                        if (goalLabel != null && goalLabel!.isNotEmpty)
                          _HeroBadge(
                            label: goalLabel!,
                            bg: ProfilePalette.lavenderSoft,
                            fg: ProfilePalette.indigo,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: const BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: ProfilePalette.border),
              ),
            ),
            child: streakLoading
                ? const Center(
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: ProfilePalette.deepGreen,
                      ),
                    ),
                  )
                : IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _HeroMetric(
                            icon: Icons.local_fire_department_rounded,
                            iconColor: ProfilePalette.amber,
                            value: streakHasError
                                ? '—'
                                : '${streak?.currentStreak ?? 0}',
                            label: 'Racha actual',
                          ),
                        ),
                        const VerticalDivider(
                          width: 12,
                          thickness: 1,
                          color: ProfilePalette.border,
                        ),
                        Expanded(
                          child: _HeroMetric(
                            icon: FontAwesomeIcons.trophy,
                            iconSize: 13,
                            iconColor: ProfilePalette.indigo,
                            value: streakHasError
                                ? '—'
                                : '${streak?.maxStreak ?? 0}',
                            label: 'Mejor racha',
                          ),
                        ),
                        const VerticalDivider(
                          width: 12,
                          thickness: 1,
                          color: ProfilePalette.border,
                        ),
                        Expanded(
                          child: _HeroMetric(
                            icon: FontAwesomeIcons.dumbbell,
                            iconSize: 13,
                            iconColor: ProfilePalette.deepGreen,
                            value: '${trainingStats.totalSessions}',
                            label: trainingStats.personalRecords > 0
                                ? '${trainingStats.personalRecords} PRs'
                                : 'Sesiones',
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _AvatarRingBadge extends StatelessWidget {
  const _AvatarRingBadge({
    required this.initials,
    required this.progress,
    required this.isOnline,
    this.avatarBytes,
    this.onTap,
  });

  final String initials;
  final double progress;
  final bool isOnline;
  final Uint8List? avatarBytes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badge = SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(70, 70),
            painter: _ProgressArcPainter(progress: progress),
          ),
          ClipOval(
            child: SizedBox(
              width: 56,
              height: 56,
              child: avatarBytes != null
                  ? Image.memory(
                      avatarBytes!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF28473F), Color(0xFF332D5A)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
            ),
          ),
          Positioned(
            left: 3,
            top: 3,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: isOnline
                    ? const Color(0xFF34D399)
                    : ProfilePalette.amber,
                shape: BoxShape.circle,
                border: Border.all(color: ProfilePalette.canvas, width: 2.2),
              ),
            ),
          ),
          if (onTap != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: ProfilePalette.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: ProfilePalette.canvas, width: 2.2),
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  size: 12,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );

    if (onTap == null) return badge;
    return Semantics(
      button: true,
      label: 'Cambiar foto de perfil',
      child: Tooltip(
        message: 'Cambiar foto de perfil',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: badge,
          ),
        ),
      ),
    );
  }
}

class _ProgressArcPainter extends CustomPainter {
  const _ProgressArcPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 2.5;
    final track = Paint()
      ..color = ProfilePalette.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(center, radius, track);

    final rect = Rect.fromCircle(center: center, radius: radius);
    final arc = Paint()
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [ProfilePalette.deepGreen, ProfilePalette.indigo],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.1, 1.0),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_ProgressArcPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({
    required this.label,
    required this.bg,
    required this.fg,
    this.icon,
  });

  final String label;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    this.iconSize = 17,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: iconSize),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ProfilePalette.ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: ProfilePalette.inkSoft,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class BiometricsBentoCard extends StatelessWidget {
  const BiometricsBentoCard({
    super.key,
    required this.targets,
    required this.onTapDetails,
  });

  final NutritionTargets targets;
  final VoidCallback onTapDetails;

  double? get _bmi {
    final w = targets.weightKg;
    final h = targets.heightCm;
    if (w == null || h == null || w <= 0 || h <= 0) return null;
    final meters = h / 100.0;
    return w / (meters * meters);
  }

  (String, Color) _bmiBadge(double bmi) {
    if (bmi < 18.5) return ('Bajo peso', ProfilePalette.indigo);
    if (bmi < 25) return ('Saludable', ProfilePalette.emerald);
    if (bmi < 30) return ('Sobrepeso', ProfilePalette.amber);
    return ('Alto', ProfilePalette.coral);
  }

  @override
  Widget build(BuildContext context) {
    final bmi = _bmi;
    final digestive = targets.digestiveHealth;
    final hasDigestiveNote =
        digestive.status == DigestiveHealthStatus.reported &&
        digestive.condition.trim().isNotEmpty;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTapDetails,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: ProfilePalette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: ProfilePalette.mintSoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.monitor_weight_outlined,
                      color: ProfilePalette.deepGreen,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Perfil físico y metas',
                          style: TextStyle(
                            color: ProfilePalette.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          'Toca para ver tu desglose metabólico',
                          style: TextStyle(
                            color: ProfilePalette.inkSoft,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: ProfilePalette.inkSoft,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _BioPill(
                      label: 'Peso',
                      value: targets.weightKg != null
                          ? '${targets.weightKg!.toStringAsFixed(1)} kg'
                          : '—',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BioPill(
                      label: 'Estatura',
                      value: targets.heightCm != null
                          ? '${targets.heightCm!.toStringAsFixed(0)} cm'
                          : '—',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BioPill(
                      label: 'IMC',
                      value: bmi != null ? bmi.toStringAsFixed(1) : '—',
                      accent: bmi != null ? _bmiBadge(bmi).$2 : null,
                      sublabel: bmi != null ? _bmiBadge(bmi).$1 : null,
                    ),
                  ),
                ],
              ),
              if (targets.calories > 0) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ProfilePalette.canvas,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _MacroChip(
                          label: 'Calorías',
                          value: '${targets.calories.round()} kcal',
                          dotColor: ProfilePalette.deepGreen,
                        ),
                      ),
                      Expanded(
                        child: _MacroChip(
                          label: 'Proteína',
                          value: '${targets.protein.round()} g',
                          dotColor: ProfilePalette.indigo,
                        ),
                      ),
                      Expanded(
                        child: _MacroChip(
                          label: 'Carbs',
                          value: '${targets.carbs.round()} g',
                          dotColor: ProfilePalette.amber,
                        ),
                      ),
                      Expanded(
                        child: _MacroChip(
                          label: 'Grasa',
                          value: '${targets.fat.round()} g',
                          dotColor: ProfilePalette.coral,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (targets.hydrationLiters != null ||
                  targets.creatineGrams != null ||
                  hasDigestiveNote) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (targets.hydrationLiters != null)
                      _TagChip(
                        icon: Icons.water_drop_outlined,
                        label:
                            'Agua ${targets.hydrationLiters!.toStringAsFixed(1)} L',
                        bg: const Color(0xFFEAF4FB),
                        fg: const Color(0xFF1A6FA8),
                      ),
                    if (targets.creatineGrams != null &&
                        targets.creatineGrams! > 0)
                      _TagChip(
                        icon: Icons.science_outlined,
                        label: 'Creatina ${targets.creatineGrams} g',
                        bg: ProfilePalette.lavenderSoft,
                        fg: ProfilePalette.indigo,
                      ),
                    if (hasDigestiveNote)
                      _TagChip(
                        icon: Icons.spa_outlined,
                        label: digestive.condition,
                        bg: ProfilePalette.mintSoft,
                        fg: ProfilePalette.deepGreen,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BioPill extends StatelessWidget {
  const _BioPill({
    required this.label,
    required this.value,
    this.accent,
    this.sublabel,
  });

  final String label;
  final String value;
  final Color? accent;
  final String? sublabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: ProfilePalette.canvas,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: ProfilePalette.inkSoft,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: accent ?? ProfilePalette.ink,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          if (sublabel != null) ...[
            const SizedBox(height: 2),
            Text(
              sublabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent ?? ProfilePalette.inkSoft,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroChip extends StatelessWidget {
  const _MacroChip({
    required this.label,
    required this.value,
    required this.dotColor,
  });

  final String label;
  final String value;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ProfilePalette.inkSoft,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: ProfilePalette.ink,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HealthEcosystemCard extends StatelessWidget {
  const HealthEcosystemCard({
    super.key,
    required this.status,
    required this.snapshot,
    required this.onTap,
  });

  final HealthSyncStatus? status;
  final HealthDailySnapshot? snapshot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isConnected = status?.isConnected ?? false;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isConnected
                  ? ProfilePalette.deepGreen.withValues(alpha: 0.25)
                  : ProfilePalette.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isConnected
                          ? ProfilePalette.mintSoft
                          : ProfilePalette.lavenderSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      isConnected
                          ? Icons.favorite_rounded
                          : Icons.favorite_outline_rounded,
                      color: isConnected
                          ? ProfilePalette.deepGreen
                          : ProfilePalette.indigo,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Google Fit',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ProfilePalette.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          status?.statusLabel ??
                              'Sincroniza pasos, FC, sueño y entrenos vía Health Connect.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ProfilePalette.inkSoft,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isConnected
                          ? ProfilePalette.mintSoft
                          : ProfilePalette.canvas,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isConnected ? 'Activo' : 'Conectar',
                      style: TextStyle(
                        color: isConnected
                            ? ProfilePalette.deepGreen
                            : ProfilePalette.ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              if (snapshot != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _HealthMiniStat(
                        icon: Icons.directions_walk_rounded,
                        label: 'Pasos',
                        value: '${snapshot!.steps}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HealthMiniStat(
                        icon: Icons.bedtime_outlined,
                        label: 'Sueño',
                        value: '${snapshot!.sleepHours.toStringAsFixed(1)} h',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HealthMiniStat(
                        icon: Icons.monitor_heart_outlined,
                        label: 'FC',
                        value: snapshot!.lastHeartRateBpm != null
                            ? '${snapshot!.lastHeartRateBpm!.round()} bpm'
                            : '—',
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthMiniStat extends StatelessWidget {
  const _HealthMiniStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: ProfilePalette.canvas,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: ProfilePalette.deepGreen),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ProfilePalette.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ProfilePalette.inkSoft,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class QuickActionTile extends StatelessWidget {
  const QuickActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tintBg,
    required this.tintFg,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color tintBg;
  final Color tintFg;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ProfilePalette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: tintBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 18, color: tintFg),
                  ),
                  if (badgeCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ProfilePalette.coral,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeCount > 9 ? '9+' : '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  else
                    const Icon(
                      Icons.arrow_outward_rounded,
                      size: 16,
                      color: ProfilePalette.inkSoft,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ProfilePalette.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ProfilePalette.inkSoft,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfileSettingsGroup extends StatelessWidget {
  const ProfileSettingsGroup({super.key, required this.items});

  final List<ProfileSettingsRow> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ProfilePalette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1)
              const Divider(
                height: 1,
                indent: 64,
                endIndent: 16,
                color: Color(0xFFEEF1EC),
              ),
          ],
        ],
      ),
    );
  }
}

class ProfileSettingsRow extends StatelessWidget {
  const ProfileSettingsRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: ProfilePalette.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ProfilePalette.inkSoft,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: ProfilePalette.inkSoft,
                    size: 20,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showMetabolicSummarySheet(
  BuildContext context,
  NutritionTargets targets,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final maxHeight = MediaQuery.sizeOf(ctx).height * 0.76;
      final rows = <(String, String)>[
        if (targets.goal != null && targets.goal!.isNotEmpty)
          ('Objetivo', targets.goal!),
        if (targets.weightKg != null)
          ('Peso actual', '${targets.weightKg!.toStringAsFixed(1)} kg'),
        if (targets.heightCm != null)
          ('Estatura', '${targets.heightCm!.toStringAsFixed(0)} cm'),
        if (targets.age != null) ('Edad', '${targets.age} años'),
        if (targets.activityLevel != null && targets.activityLevel!.isNotEmpty)
          ('Nivel de actividad', targets.activityLevel!),
        if (targets.trainingDaysPerWeek != null)
          ('Días de entreno / semana', '${targets.trainingDaysPerWeek} días'),
        if (targets.bmrCalories != null)
          ('Tasa metabólica basal (BMR)', '${targets.bmrCalories} kcal'),
        if (targets.tdeeCalories != null)
          ('Gasto diario estimado (TDEE)', '${targets.tdeeCalories} kcal'),
        if (targets.calories > 0)
          ('Meta calórica diaria', '${targets.calories.round()} kcal'),
        if (targets.hydrationLiters != null)
          ('Hidratación objetivo', '${targets.hydrationLiters!.toStringAsFixed(1)} L / día'),
        if (targets.creatineGrams != null && targets.creatineGrams! > 0)
          ('Creatina diaria', '${targets.creatineGrams} g'),
        if (targets.digestiveHealth.status == DigestiveHealthStatus.reported &&
            targets.digestiveHealth.condition.isNotEmpty)
          ('Salud digestiva', targets.digestiveHealth.condition),
      ];

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              const Text(
                'Resumen metabólico',
                style: TextStyle(
                  color: ProfilePalette.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Datos sincronizados desde tu plan nutricional en NutriApp.',
                style: TextStyle(color: ProfilePalette.inkSoft, fontSize: 13),
              ),
              const SizedBox(height: 16),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Aún no has configurado tus datos biométricos. Puedes hacerlo desde la pestaña NutriApp.',
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(
                      height: 1,
                      color: Color(0xFFEEF1EC),
                    ),
                    itemBuilder: (_, index) {
                      final item = rows[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.$1,
                                style: const TextStyle(
                                  color: ProfilePalette.inkSoft,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              item.$2,
                              style: const TextStyle(
                                color: ProfilePalette.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showPrivacyAndAccountSheet(
  BuildContext context, {
  required String email,
  required String userId,
  required bool isOnline,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Privacidad y datos',
              style: TextStyle(
                color: ProfilePalette.ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 14),
            _SheetInfoTile(
              icon: Icons.storage_rounded,
              title: 'Respaldo automático',
              body:
                  'Tus rutinas, sesiones y comidas se guardan en tu dispositivo para funcionar sin internet y se sincronizan automáticamente con tu cuenta.',
            ),
            const SizedBox(height: 10),
            _SheetInfoTile(
              icon: Icons.health_and_safety_outlined,
              title: 'Permisos de Salud de Android',
              body:
                  'Solo leemos y escribimos los tipos de datos que autorices explícitamente en Health Connect (pasos, sueño, FC, hidratación y entrenos).',
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ProfilePalette.canvas,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ProfilePalette.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          email,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: ProfilePalette.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isOnline
                              ? 'Sincronización en la nube activa'
                              : 'Guardando cambios en el dispositivo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: ProfilePalette.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showAboutTrackerFitSheet(
  BuildContext context, {
  required bool hasGeminiKey,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: ProfilePalette.ink,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: ProfilePalette.mint,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TrackerFit · SmartFit AI',
                        style: TextStyle(
                          color: ProfilePalette.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Text(
                        'Versión 1.4.1 · NutriApp + Tracker',
                        style: TextStyle(
                          color: ProfilePalette.inkSoft,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SheetInfoTile(
              icon: Icons.bolt_rounded,
              title: 'Asistente IA',
              body: hasGeminiKey
                  ? 'Asistente listo para consultas rápidas, nutrición y entrenamiento.'
                  : 'El asistente IA no está disponible temporalmente.',
            ),
            const SizedBox(height: 10),
            const _SheetInfoTile(
              icon: Icons.support_agent_rounded,
              title: 'Ayuda y diagnóstico',
              body:
                  'Si notas datos desactualizados, desliza hacia abajo en Perfil o toca "Sincronización en la nube" para revalidar la conexión.',
            ),
          ],
        ),
      ),
    ),
  );
}

class _SheetInfoTile extends StatelessWidget {
  const _SheetInfoTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ProfilePalette.canvas,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: ProfilePalette.deepGreen),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: ProfilePalette.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    color: ProfilePalette.inkSoft,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum ProfilePhotoAction { gallery, camera, remove }

Future<ProfilePhotoAction?> showProfilePhotoPickerSheet(
  BuildContext context, {
  required String initials,
  required Uint8List? currentPhoto,
}) {
  return showModalBottomSheet<ProfilePhotoAction>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipOval(
              child: SizedBox(
                width: 84,
                height: 84,
                child: currentPhoto != null
                    ? Image.memory(
                        currentPhoto,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      )
                    : Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF28473F), Color(0xFF332D5A)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Foto de perfil',
              style: TextStyle(
                color: ProfilePalette.ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Elige una imagen de tu galería o toma una foto nueva.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ProfilePalette.inkSoft, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ProfileSettingsGroup(
              items: [
                ProfileSettingsRow(
                  icon: Icons.photo_library_outlined,
                  iconBg: ProfilePalette.mintSoft,
                  iconColor: ProfilePalette.deepGreen,
                  title: 'Elegir de la galería',
                  subtitle: 'Selecciona una foto guardada en tu dispositivo.',
                  onTap: () => Navigator.pop(ctx, ProfilePhotoAction.gallery),
                ),
                ProfileSettingsRow(
                  icon: Icons.photo_camera_outlined,
                  iconBg: ProfilePalette.lavenderSoft,
                  iconColor: ProfilePalette.indigo,
                  title: 'Tomar una foto',
                  subtitle: 'Usa la cámara para capturar tu foto ahora.',
                  onTap: () => Navigator.pop(ctx, ProfilePhotoAction.camera),
                ),
                if (currentPhoto != null)
                  ProfileSettingsRow(
                    icon: Icons.delete_outline_rounded,
                    iconBg: ProfilePalette.coral.withValues(alpha: 0.10),
                    iconColor: ProfilePalette.coral,
                    title: 'Quitar foto actual',
                    subtitle: 'Volver a mostrar tus iniciales.',
                    onTap: () => Navigator.pop(ctx, ProfilePhotoAction.remove),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

ImageSource? imageSourceForProfileAction(ProfilePhotoAction action) {
  return switch (action) {
    ProfilePhotoAction.gallery => ImageSource.gallery,
    ProfilePhotoAction.camera => ImageSource.camera,
    ProfilePhotoAction.remove => null,
  };
}

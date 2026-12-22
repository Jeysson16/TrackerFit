import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/app_config.dart';
import '../../../../core/services/bootstrap_status.dart';
import '../../../../core/services/health_connect_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../ai_chat/presentation/widgets/quick_ai_chat_sheet.dart';
import '../../../gamification/services/gamification_service.dart';
import '../../../notifications/presentation/screens/notifications_sheet.dart';
import '../../../notifications/providers/notifications_provider.dart';
import '../../../nutrition/presentation/providers/nutrition_provider.dart';
import '../../../nutrition/presentation/screens/nutrition_history_screen.dart';
import '../../../training/presentation/screens/workouts_stats_screen.dart';
import '../../providers/profile_photo_provider.dart';
import '../widgets/profile_bento_widgets.dart';
import 'health_sync_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _revalidating = false;

  ProfileTrainingStats _readLocalTrainingStats() {
    var totalSessions = 0;
    var personalRecords = 0;
    var sessionsThisWeek = 0;

    try {
      if (Hive.isBoxOpen(LocalStorageService.workoutSummaryBoxName)) {
        final box = Hive.box(LocalStorageService.workoutSummaryBoxName);
        totalSessions = box.length;
        final weekAgo = DateTime.now().subtract(const Duration(days: 7));
        for (final entry in box.values) {
          if (entry is Map) {
            final rawDate = entry['completed_at'] ?? entry['completedAt'];
            if (rawDate is String) {
              final parsed = DateTime.tryParse(rawDate);
              if (parsed != null && parsed.isAfter(weekAgo)) {
                sessionsThisWeek++;
              }
            }
          }
        }
      }
      if (Hive.isBoxOpen(LocalStorageService.personalRecordBoxName)) {
        personalRecords =
            Hive.box(LocalStorageService.personalRecordBoxName).length;
      }
    } catch (_) {
    }

    return ProfileTrainingStats(
      totalSessions: totalSessions,
      personalRecords: personalRecords,
      sessionsThisWeek: sessionsThisWeek,
    );
  }

  Future<void> _revalidateConnection({bool showSuccessSnack = true}) async {
    if (_revalidating) return;
    setState(() => _revalidating = true);
    try {
      await ref.read(appAuthServiceProvider).ensureSignedIn();
      ref.invalidate(streakProvider);
      ref.invalidate(nutritionTargetsProvider);
      ref.invalidate(healthSyncStatusProvider);
      ref.invalidate(healthDailySnapshotProvider);
      if (!mounted) return;
      if (showSuccessSnack) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Datos sincronizados correctamente.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo actualizar la sincronización. Intenta de nuevo.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _revalidating = false);
      }
    }
  }

  void _copyUid(String userId) {
    Clipboard.setData(ClipboardData(text: userId));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('UID copiado al portapapeles.')),
    );
  }

  String _initialsFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'TF';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _changeProfilePhoto(String displayName) async {
    final currentPhoto = ref.read(profilePhotoProvider);
    final action = await showProfilePhotoPickerSheet(
      context,
      initials: _initialsFor(displayName),
      currentPhoto: currentPhoto,
    );
    if (action == null || !mounted) return;

    final notifier = ref.read(profilePhotoProvider.notifier);
    if (action == ProfilePhotoAction.remove) {
      await notifier.removePhoto();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto de perfil eliminada.')),
      );
      return;
    }

    final source = imageSourceForProfileAction(action);
    if (source == null) return;
    try {
      final updated = await notifier.pickPhoto(source);
      if (!mounted) return;
      if (updated) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto de perfil actualizada.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo cargar la foto: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final streakAsync = ref.watch(streakProvider);
    final targetsAsync = ref.watch(nutritionTargetsProvider);
    final healthStatusAsync = ref.watch(healthSyncStatusProvider);
    final healthSnapshotAsync = ref.watch(healthDailySnapshotProvider);
    final notificationsState = ref.watch(notificationsProvider);
    final avatarBytes = ref.watch(profilePhotoProvider);
    final email = ref.watch(currentUserEmailProvider) ?? 'Sin correo';
    final userId = ref.watch(currentUserIdProvider) ?? 'Sin UID';
    final displayName = AppConfig.seedDisplayName;
    final bootstrapError = firebaseBootstrapError.value;
    final isOnline = bootstrapError == null && userId != 'Sin UID';
    final trainingStats = _readLocalTrainingStats();
    final targets = targetsAsync.valueOrNull;
    final unreadCount = notificationsState.unreadCount;
    final activeReminders =
        notificationsState.reminders.where((r) => r.enabled).length;

    return Scaffold(
      backgroundColor: ProfilePalette.canvas,
      appBar: AppBar(
        backgroundColor: ProfilePalette.canvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Perfil',
          style: TextStyle(
            color: ProfilePalette.ink,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Notificaciones',
              onPressed: () => showNotificationsSheet(context),
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(
                    Icons.notifications_none_rounded,
                    color: ProfilePalette.ink,
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 15,
                          minHeight: 15,
                        ),
                        decoration: BoxDecoration(
                          color: ProfilePalette.coral,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: ProfilePalette.canvas,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: ProfilePalette.deepGreen,
        onRefresh: () => _revalidateConnection(showSuccessSnack: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
          children: [
            ProfileHeroCard(
              displayName: displayName,
              email: email,
              userId: userId == 'Sin UID' ? null : userId,
              isOnline: isOnline,
              streak: streakAsync.valueOrNull,
              streakLoading: streakAsync.isLoading,
              streakHasError: streakAsync.hasError,
              trainingStats: trainingStats,
              goalLabel: targets?.goal,
              avatarBytes: avatarBytes,
              onTapAvatar: () => _changeProfilePhoto(displayName),
              onCopyUid: () => _copyUid(userId),
              onRevalidate: _revalidateConnection,
            ),
            if (bootstrapError != null) ...[
              const SizedBox(height: 14),
              _FirebaseAlertBanner(
                errorText: bootstrapError,
                onRetry: _revalidateConnection,
              ),
            ],
            if (streakAsync.hasError) ...[
              const SizedBox(height: 12),
              _StreakRetryBanner(
                onRetry: () => ref.invalidate(streakProvider),
              ),
            ],
            if (targets != null) ...[
              const SizedBox(height: 20),
              const _SectionLabel(title: 'BIOMETRÍA Y PLAN'),
              const SizedBox(height: 8),
              BiometricsBentoCard(
                targets: targets,
                onTapDetails: () => showMetabolicSummarySheet(context, targets),
              ),
            ],
            const SizedBox(height: 20),
            const _SectionLabel(title: 'ECOSISTEMA DE SALUD'),
            const SizedBox(height: 8),
            HealthEcosystemCard(
              status: healthStatusAsync.valueOrNull,
              snapshot: healthSnapshotAsync.valueOrNull,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HealthSyncScreen()),
                );
              },
            ),
            const SizedBox(height: 20),
            const _SectionLabel(title: 'ACCESOS RÁPIDOS'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: QuickActionTile(
                    icon: Icons.bar_chart_rounded,
                    title: 'Estadísticas',
                    subtitle: trainingStats.sessionsThisWeek > 0
                        ? '${trainingStats.sessionsThisWeek} esta semana'
                        : 'Entrenos y PRs',
                    tintBg: ProfilePalette.lavenderSoft,
                    tintFg: ProfilePalette.indigo,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const WorkoutsStatsScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: QuickActionTile(
                    icon: Icons.restaurant_menu_rounded,
                    title: 'Nutrición',
                    subtitle: 'Historial y macros',
                    tintBg: ProfilePalette.mintSoft,
                    tintFg: ProfilePalette.deepGreen,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NutritionHistoryScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: QuickActionTile(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Coach IA',
                    subtitle: 'Consultas rápidas',
                    tintBg: ProfilePalette.ink,
                    tintFg: ProfilePalette.mint,
                    onTap: () => showQuickAiChatSheet(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: QuickActionTile(
                    icon: Icons.alarm_rounded,
                    title: 'Recordatorios',
                    subtitle: '$activeReminders activos',
                    tintBg: ProfilePalette.amberSoft,
                    tintFg: ProfilePalette.amber,
                    badgeCount: unreadCount,
                    onTap: () => showNotificationsSheet(context, initialTab: 1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _SectionLabel(title: 'CUENTA Y AJUSTES'),
            const SizedBox(height: 8),
            ProfileSettingsGroup(
              items: [
                ProfileSettingsRow(
                  icon: Icons.cloud_sync_rounded,
                  iconBg: ProfilePalette.mintSoft,
                  iconColor: ProfilePalette.deepGreen,
                  title: 'Sincronización en la nube',
                  subtitle: isOnline
                      ? 'Cuenta sincronizada · Toca para actualizar'
                      : 'Sin conexión · Toca para sincronizar',
                  trailing: _revalidating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _revalidateConnection,
                ),
                ProfileSettingsRow(
                  icon: Icons.notifications_active_outlined,
                  iconBg: ProfilePalette.amberSoft,
                  iconColor: ProfilePalette.amber,
                  title: 'Notificaciones y alertas',
                  subtitle:
                      'Comidas, hidratación y recordatorios de entrenamiento.',
                  onTap: () => showNotificationsSheet(context, initialTab: 1),
                ),
                ProfileSettingsRow(
                  icon: Icons.shield_outlined,
                  iconBg: ProfilePalette.lavenderSoft,
                  iconColor: ProfilePalette.indigo,
                  title: 'Privacidad y datos',
                  subtitle:
                      'Respaldo en la nube y permisos de salud.',
                  onTap: () => showPrivacyAndAccountSheet(
                    context,
                    email: email,
                    userId: userId,
                    isOnline: isOnline,
                  ),
                ),
                ProfileSettingsRow(
                  icon: Icons.info_outline_rounded,
                  iconBg: ProfilePalette.canvas,
                  iconColor: ProfilePalette.ink,
                  title: 'Acerca de TrackerFit',
                  subtitle: 'Versión 1.4.1, módulos activos y soporte.',
                  onTap: () => showAboutTrackerFitSheet(
                    context,
                    hasGeminiKey: AppConfig.hasGeminiApiKey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Center(
              child: Text(
                'TrackerFit · NutriApp & Tracker · v1.4.1',
                style: TextStyle(
                  color: ProfilePalette.inkSoft.withValues(alpha: 0.72),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: const TextStyle(
          color: ProfilePalette.inkSoft,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

class _FirebaseAlertBanner extends StatelessWidget {
  const _FirebaseAlertBanner({
    required this.errorText,
    required this.onRetry,
  });

  final String errorText;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ProfilePalette.amberSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFD8A8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: ProfilePalette.amber,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sincronización pendiente',
                  style: TextStyle(
                    color: ProfilePalette.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Tus datos se guardan en el dispositivo y se sincronizarán cuando vuelva la conexión.',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ProfilePalette.inkSoft,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}

class _StreakRetryBanner extends StatelessWidget {
  const _StreakRetryBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ProfilePalette.coral.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: ProfilePalette.coral,
            size: 18,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'No se pudo cargar tu racha desde la nube.',
              style: TextStyle(
                color: ProfilePalette.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
  }
}

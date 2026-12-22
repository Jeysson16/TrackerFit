import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/gemini_quick_chat_service.dart';
import '../../../../core/services/sync_controller.dart';
import 'package:flutter/services.dart';
import '../../../ai_chat/presentation/widgets/quick_ai_chat_sheet.dart';
import '../../../notifications/presentation/screens/notifications_sheet.dart';
import '../../../notifications/providers/notifications_provider.dart';
import '../widgets/module_header.dart';
import '../../../nutrition/presentation/screens/nutrition_dashboard.dart';
import '../../../training/presentation/screens/training_screen.dart';
import '../../../gamification/presentation/widgets/celebration_overlay.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../profile/providers/profile_photo_provider.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  static const _nutriBg = Color(0xFFF5F7F2);
  static const _trackerBg = Color(0xFFF6F5FA);

  @override
  Widget build(BuildContext context) {
    ref.watch(syncControllerProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final profileAvatarBytes = ref.watch(profilePhotoProvider);
    return DefaultTabController(
      length: 2,
      initialIndex: 1,
      child: CelebrationOverlay(
        child: Builder(
          builder: (tabContext) {
            final controller = DefaultTabController.of(tabContext);
            return AnimatedBuilder(
              animation: controller.animation ?? controller,
              builder: (context, child) {
                final t = (controller.animation?.value ??
                        controller.index.toDouble())
                    .clamp(0.0, 1.0);
                final bgColor = Color.lerp(_nutriBg, _trackerBg, t)!;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.dark.copyWith(
                    statusBarColor: bgColor,
                  ),
                  child: Scaffold(
                    backgroundColor: bgColor,
                    body: SafeArea(
                      bottom: false,
                      child: Column(
                        children: [
                          ModuleHeader(
                            unreadNotificationsCount: unreadCount,
                            profileAvatarBytes: profileAvatarBytes,
                            onAiChat: () {
                              showQuickAiChatSheet(
                                tabContext,
                                initialMode: controller.index == 0
                                    ? QuickAiMode.nutrition
                                    : QuickAiMode.general,
                              );
                            },
                            onNotifications: () =>
                                showNotificationsSheet(tabContext),
                            onProfile: () => Navigator.of(tabContext).push(
                              MaterialPageRoute(
                                builder: (_) => const ProfileScreen(),
                              ),
                            ),
                          ),
                          child!,
                        ],
                      ),
                    ),
                  ),
                );
              },
              child: const Expanded(
                child: TabBarView(
                  children: [
                    _ModulePage(child: NutritionDashboard()),
                    _ModulePage(child: TrainingScreen()),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ModulePage extends StatefulWidget {
  const _ModulePage({required this.child});
  final Widget child;
  @override
  State<_ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<_ModulePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

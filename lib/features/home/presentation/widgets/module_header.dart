import 'dart:typed_data';

import 'package:flutter/material.dart';

class ModuleHeader extends StatelessWidget {
  const ModuleHeader({
    super.key,
    required this.onProfile,
    this.onAiChat,
    this.onNotifications,
    this.unreadNotificationsCount = 0,
    this.profileAvatarBytes,
  });

  final VoidCallback onProfile;
  final VoidCallback? onAiChat;
  final VoidCallback? onNotifications;
  final int unreadNotificationsCount;
  final Uint8List? profileAvatarBytes;

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.maybeOf(context);
    final listenable = controller?.animation ?? controller;

    if (listenable == null) {
      return _buildContent(context, 1.0);
    }

    return AnimatedBuilder(
      animation: listenable,
      builder: (context, _) {
        final t = (controller!.animation?.value ?? controller.index.toDouble())
            .clamp(0.0, 1.0);
        return _buildContent(context, t);
      },
    );
  }

  Widget _buildContent(BuildContext context, double t) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 360;
    final stacked = MediaQuery.textScalerOf(context).scale(14) > 19;
    final buttonSize = compact ? 36.0 : 38.0;
    final buttonRadius = buttonSize / 2;
    final actionGap = compact ? 4.0 : 6.0;

    final pillBg = Color.lerp(
      const Color(0xFFE7EFE9),
      const Color(0xFFECEAF5),
      t,
    )!;
    final pillBorder = Color.lerp(
      const Color(0xFFD7E5DB),
      const Color(0xFFDFDBF0),
      t,
    )!;
    final activePill = Color.lerp(
      const Color(0xFF123C32),
      const Color(0xFF222038),
      t,
    )!;
    final unselectedText = Color.lerp(
      const Color(0xFF3E524A),
      const Color(0xFF4A465C),
      t,
    )!;
    final iconBorder = Color.lerp(
      const Color(0xFFDCE7DF),
      const Color(0xFFE3DFF2),
      t,
    )!;
    final aiSparkle = Color.lerp(
      const Color(0xFFB2E9AA),
      const Color(0xFFCFC6FF),
      t,
    )!;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 12 : 16,
        10,
        compact ? 12 : 16,
        8,
      ),
      child: Row(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: pillBorder),
              ),
              child: TabBar(
                padding: const EdgeInsets.all(3),
                labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                dividerHeight: 0,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: activePill,
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: activePill.withValues(alpha: 0.16),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                labelColor: Colors.white,
                unselectedLabelColor: unselectedText,
                labelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
                tabs: [
                  for (final training in [false, true])
                    Tab(
                      height: stacked ? 58 : 42,
                      child: Flex(
                        direction: stacked ? Axis.vertical : Axis.horizontal,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ModuleMark(
                            training: training,
                            size: compact ? 20 : 22,
                          ),
                          SizedBox(
                            width: stacked ? 0 : (compact ? 4 : 6),
                            height: stacked ? 2 : 0,
                          ),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(training ? 'Tracker' : 'NutriApp'),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(width: compact ? 6 : 10),
          if (onAiChat != null) ...[
            IconButton(
              tooltip: 'Chat rápido IA',
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: buttonSize,
                minHeight: buttonSize,
              ),
              visualDensity: VisualDensity.compact,
              onPressed: onAiChat,
              icon: CircleAvatar(
                radius: buttonRadius,
                backgroundColor: activePill,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: aiSparkle,
                  size: 18,
                ),
              ),
            ),
            SizedBox(width: actionGap),
          ],
          if (onNotifications != null) ...[
            IconButton(
              tooltip: 'Notificaciones',
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: buttonSize,
                minHeight: buttonSize,
              ),
              visualDensity: VisualDensity.compact,
              onPressed: onNotifications,
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: buttonSize,
                    height: buttonSize,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: iconBorder),
                    ),
                    child: Icon(
                      Icons.notifications_none_rounded,
                      color: activePill,
                      size: 19,
                    ),
                  ),
                  if (unreadNotificationsCount > 0)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9483B),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Text(
                          unreadNotificationsCount > 9
                              ? '9+'
                              : '$unreadNotificationsCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: actionGap),
          ],
          IconButton(
            tooltip: 'Perfil',
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(
              minWidth: buttonSize,
              minHeight: buttonSize,
            ),
            visualDensity: VisualDensity.compact,
            onPressed: onProfile,
            icon: Container(
              width: buttonSize,
              height: buttonSize,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: iconBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: profileAvatarBytes != null
                  ? Image.memory(
                      profileAvatarBytes!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : Icon(
                      Icons.person_outline_rounded,
                      color: activePill,
                      size: 19,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class ModuleMark extends StatelessWidget {
  const ModuleMark({super.key, required this.training, this.size = 25});
  final double size;
  final bool training;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _MarkPainter(training)),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.training);
  final bool training;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 28, size.height / 28);
    final ink = Paint()
      ..color = training ? const Color(0xffbeb7ff) : const Color(0xffb2e9aa);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 28, 28),
        const Radius.circular(8),
      ),
      ink,
    );
    ink.color = training ? const Color(0xff302858) : const Color(0xff24492f);
    if (training) {
      canvas.drawPath(
        Path()
          ..moveTo(5, 7)
          ..lineTo(24, 7)
          ..lineTo(22, 12)
          ..lineTo(17, 12)
          ..lineTo(13, 22)
          ..lineTo(8, 22)
          ..lineTo(12, 12)
          ..lineTo(3, 12)
          ..close(),
        ink,
      );
      canvas.drawPath(
        Path()
          ..moveTo(17, 16)
          ..lineTo(22, 16)
          ..lineTo(19.5, 22)
          ..lineTo(14.5, 22)
          ..close(),
        ink,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(5, 14)
          ..quadraticBezierTo(13, 12, 23, 14)
          ..quadraticBezierTo(20, 24, 12, 22)
          ..quadraticBezierTo(7, 21, 5, 14)
          ..close(),
        ink,
      );
      canvas.drawPath(
        Path()
          ..moveTo(12, 12)
          ..quadraticBezierTo(12, 5, 21, 5)
          ..quadraticBezierTo(20, 11, 12, 12)
          ..close(),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      training != oldDelegate.training;
}

import 'package:flutter/material.dart';
import 'module_header.dart';

class CoverPanel extends StatelessWidget {
  const CoverPanel({
    super.key,
    required this.training,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final bool training;
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: ColoredBox(
      color: training ? const Color(0xff222038) : const Color(0xff123c32),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            top: -21,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: -.16,
                  child: Opacity(
                    opacity: .10,
                    child: ModuleMark(training: training, size: 150),
                  ),
                ),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Matte Obsidian drag-to-dismiss modal sheet grabber pill.
///
/// Standardized 36x4 dp grabber pill with subtle translucent specular contrast
/// and accessible drag-handle semantics.
class SiqueSheetGrabber extends StatelessWidget {
  const SiqueSheetGrabber({
    super.key,
    this.width = 36.0,
    this.height = 4.0,
    this.color,
    this.margin = const EdgeInsets.only(top: 8.0, bottom: 12.0),
  });

  final double width;
  final double height;
  final Color? color;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Drag handle to dismiss modal sheet',
      container: true,
      child: Center(
        child: Container(
          margin: margin,
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color ?? context.sc.textMuted.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
      ),
    );
  }
}

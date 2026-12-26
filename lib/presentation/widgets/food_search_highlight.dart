import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Renders a food title with matching substring highlights.
class FoodSearchHighlight extends StatelessWidget {
  const FoodSearchHighlight({
    super.key,
    required this.name,
    required this.query,
  });

  final String name;
  final String query;

  @override
  Widget build(BuildContext context) {
    final trimmed = query.trim();
    if (trimmed.isEmpty ||
        !name.toLowerCase().contains(trimmed.toLowerCase())) {
      return Text(
        name,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: context.sc.textPrimary,
        ),
      );
    }

    final lowerName = name.toLowerCase();
    final lowerQuery = trimmed.toLowerCase();
    final spans = <TextSpan>[];
    int start = 0;
    final baseStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: context.sc.textPrimary,
    );
    final matchStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: context.sc.activeBlueText,
      backgroundColor: context.sc.activeBlue.withValues(alpha: 0.14),
    );

    while (start < name.length) {
      final index = lowerName.indexOf(lowerQuery, start);
      if (index < 0) {
        spans.add(TextSpan(text: name.substring(start), style: baseStyle));
        break;
      }
      if (index > start) {
        spans.add(
          TextSpan(text: name.substring(start, index), style: baseStyle),
        );
      }
      spans.add(
        TextSpan(
          text: name.substring(index, index + lowerQuery.length),
          style: matchStyle,
        ),
      );
      start = index + lowerQuery.length;
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

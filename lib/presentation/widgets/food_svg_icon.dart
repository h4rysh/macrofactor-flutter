import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Renders a vector food SVG from the bundled asset library with graceful fallback.
class FoodSvgIcon extends StatelessWidget {
  const FoodSvgIcon({
    super.key,
    this.iconSvg,
    this.iconName,
    this.size = 40.0,
  });

  final String? iconSvg;
  final String? iconName;
  final double size;

  static const Set<String> bundledIcons = {
    'i1.svg',
    'i2.svg',
    'i3.svg',
    'i4.svg',
    'i5.svg',
    'i6.svg',
    'i7.svg',
    'i13.svg',
    'i14.svg',
    'i20.svg',
    'i21.svg',
    'i22.svg',
    'i23.svg',
    'i24.svg',
    'i101.svg',
    'i102.svg',
    'i103.svg',
    'i104.svg',
    'i105.svg',
    'i201.svg',
    'i202.svg',
    'i301.svg',
    'i401.svg',
    'i402.svg',
    'i501.svg',
    'i549.svg',
    'i601.svg',
    'i602.svg',
    'i701.svg',
    'i740.svg',
  };

  String get resolvedIconSvg => _normalizeIcon(iconSvg ?? iconName);

  static String _normalizeIcon(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'i1.svg';
    final clean = raw.trim().toLowerCase();

    // Map common food category tokens to verified bundled SVGs
    switch (clean) {
      case 'veg':
      case 'vegetable':
      case 'vegetarian':
        return 'i740.svg'; // mixed vegetables
      case 'meat':
      case 'non-veg':
      case 'non_veg':
      case 'poultry':
      case 'fish':
      case 'beef':
      case 'chicken':
        return 'i201.svg'; // meat & protein
      case 'dairy':
      case 'milk':
      case 'cheese':
      case 'paneer':
        return 'i101.svg'; // dairy & milk
      case 'grain':
      case 'grains':
      case 'cereal':
      case 'rice':
      case 'roti':
        return 'i549.svg'; // grains & rice
    }

    // Map missing legacy numbered icon refs to valid bundled SVGs
    const remapped = {
      'i8.svg': 'i549.svg',
      'i9.svg': 'i549.svg',
      'i11.svg': 'i1.svg',
    };
    if (remapped.containsKey(clean)) {
      return remapped[clean]!;
    }

    // Numbered icon format: i123 or i123.svg
    if (RegExp(r'^i\d+\.svg$').hasMatch(clean)) {
      return bundledIcons.contains(clean) ? clean : 'i1.svg';
    }
    if (RegExp(r'^i\d+$').hasMatch(clean)) {
      final candidate = remapped['$clean.svg'] ?? '$clean.svg';
      return bundledIcons.contains(candidate) ? candidate : 'i1.svg';
    }

    // Safe general food icon fallback
    return 'i1.svg';
  }

  @override
  Widget build(BuildContext context) {
    final assetPath = 'assets/foods/$resolvedIconSvg';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.sc.surface,
        borderRadius: BorderRadius.circular(size * 0.25),
        border: Border.all(color: context.sc.cardBorder, width: 1),
      ),
      padding: EdgeInsets.all(size * 0.15),
      child: SvgPicture.asset(
        assetPath,
        width: size * 0.7,
        height: size * 0.7,
        placeholderBuilder: (_) => Icon(
          Icons.restaurant_menu,
          size: size * 0.5,
          color: context.sc.textSecondary,
        ),
        errorBuilder: (_, __, ___) => Icon(
          Icons.restaurant_menu,
          size: size * 0.5,
          color: context.sc.textSecondary,
        ),
      ),
    );
  }
}

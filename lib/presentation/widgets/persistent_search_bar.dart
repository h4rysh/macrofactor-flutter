import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// Persistent quick search bar docked above the bottom nav bar.
/// Styled with Apple Liquid Glass frosted obsidian blur and tactile response.
class PersistentSearchBar extends StatelessWidget {
  const PersistentSearchBar({
    super.key,
    required this.onSearchTap,
    required this.onCustomFoodTap,
    this.onBarcodeTap,
  });

  final VoidCallback onSearchTap;
  final VoidCallback onCustomFoodTap;
  final VoidCallback? onBarcodeTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: context.sc.dockBackground,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: context.sc.dockBorder,
                width: 0.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: context.sc.cardShadow,
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                // Search Icon & Prompt with tactile bounce
                Expanded(
                  child: SiqueBouncy(
                    onTap: () {
                      AppHaptics.lightImpact();
                      onSearchTap();
                    },
                    scaleDown: 0.98,
                    child: Container(
                      color: Colors.transparent,
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: context.sc.textSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Search for a food',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: context.sc.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                if (onBarcodeTap != null)
                  Semantics(
                    button: true,
                    label: 'Scan barcode',
                    child: SiqueBouncy(
                      scaleDown: 0.90,
                      onTap: () {
                        AppHaptics.lightImpact();
                        onBarcodeTap!();
                      },
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 20,
                          color: context.sc.activeBlue,
                        ),
                      ),
                    ),
                  ),

                // Custom Food / Plate shortcut
                Semantics(
                  button: true,
                  label: 'Quick custom food log',
                  child: SiqueBouncy(
                    scaleDown: 0.90,
                    onTap: () {
                      AppHaptics.lightImpact();
                      onCustomFoodTap();
                    },
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.transparent,
                        ),
                        child: Icon(
                          Icons.bolt_rounded,
                          size: 20,
                          color: context.sc.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

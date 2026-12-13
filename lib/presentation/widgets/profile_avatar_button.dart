import 'package:flutter/material.dart';
import 'package:sique/domain/models/user_account.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_bouncy.dart';

/// 36x36 (or customizable) circular profile avatar button with SiqueBouncy tactile feedback.
/// Displays user photo if available, user initial if authenticated, or guest person icon.
class ProfileAvatarButton extends StatelessWidget {
  const ProfileAvatarButton({
    super.key,
    this.user,
    this.size = 36.0,
    this.onTap,
  });

  final UserAccount? user;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isAuthenticated = user?.isAuthenticated ?? false;
    final label = user != null && user!.displayName.isNotEmpty
        ? 'Profile: ${user!.displayName}'
        : 'Profile: Guest user';

    return Semantics(
      button: true,
      label: label,
      tooltip: 'Profile & Account Settings',
      child: Tooltip(
        message: 'Profile & Account Settings',
        child: SiqueBouncy(
          onTap: onTap,
          scaleDown: 0.92,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.sc.cardElevated,
                  border: Border.all(
                    color: isAuthenticated
                        ? context.sc.activeBlue.withValues(alpha: 0.7)
                        : context.sc.cardBorder,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isAuthenticated
                              ? context.sc.activeBlue
                              : Theme.of(context).colorScheme.shadow)
                          .withValues(alpha: 0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: _buildAvatarContent(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarContent(BuildContext context) {
    final photoUrl = user?.photoUrl?.trim();
    final uri =
        photoUrl != null && photoUrl.isNotEmpty ? Uri.tryParse(photoUrl) : null;
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
      return Image.network(
        photoUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildFallback(context),
      );
    }
    return _buildFallback(context);
  }

  Widget _buildFallback(BuildContext context) {
    final sc = context.sc;
    final u = user;
    if (u != null && u.isAuthenticated && u.displayName.trim().isNotEmpty) {
      final initial = u.displayName.trim().characters.first.toUpperCase();
      return Container(
        color: sc.activeBlue.withValues(alpha: 0.2),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            fontSize: size * 0.44,
            fontWeight: FontWeight.w800,
            color: sc.textPrimary,
          ),
        ),
      );
    }
    return Container(
      color: sc.cardElevated,
      alignment: Alignment.center,
      child: Icon(
        Icons.person_rounded,
        size: size * 0.55,
        color: sc.textSecondary,
      ),
    );
  }
}

import 'package:animated_icon/animated_icon.dart';
import 'package:material_ui/material_ui.dart';

import 'spendwise_animated_icon.dart';

/// Reusable centered empty or placeholder view with accessible spacing.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    this.animatedIcon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final AnimateIcons? animatedIcon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                  child: animatedIcon != null
                      ? SpendWiseAnimatedIcon(
                          key: ValueKey('empty_${animatedIcon!.name}'),
                          animateIcon: animatedIcon!,
                          iconType: IconType.animatedOnTap,
                          size: 34,
                          color: colorScheme.onPrimaryContainer,
                          onTap: () {},
                        )
                      : Icon(icon, size: 32),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (action != null) ...[const SizedBox(height: 20), action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

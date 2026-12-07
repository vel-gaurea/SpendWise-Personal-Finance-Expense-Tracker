import 'package:animated_icon/animated_icon.dart';
// animated_icon 1.0.0 internally uses InkWell from flutter/material.dart, which
// requires a flutter/material.dart Material ancestor when hosted inside material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as m;
import 'package:material_ui/material_ui.dart';

/// Lightweight wrapper around [AnimateIcon] that provides a compatible Material
/// ancestor for ink splashes inside `material_ui` scaffolds.
class SpendWiseAnimatedIcon extends StatelessWidget {
  const SpendWiseAnimatedIcon({
    super.key,
    required this.animateIcon,
    required this.onTap,
    this.iconType = IconType.animatedOnTap,
    this.size = 24,
    this.color,
    this.toolTip,
  });

  final AnimateIcons animateIcon;
  final VoidCallback onTap;
  final IconType iconType;
  final double size;
  final Color? color;
  final String? toolTip;

  @override
  Widget build(BuildContext context) {
    return m.Material(
      type: m.MaterialType.transparency,
      child: AnimateIcon(
        key: ValueKey(animateIcon),
        animateIcon: animateIcon,
        iconType: iconType,
        height: size,
        width: size,
        color: color ?? Theme.of(context).colorScheme.onSurface,
        toolTip: toolTip,
        onTap: onTap,
      ),
    );
  }
}

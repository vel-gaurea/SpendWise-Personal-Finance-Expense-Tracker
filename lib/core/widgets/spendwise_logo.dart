import 'package:material_ui/material_ui.dart';

/// Rounded SpendWise brand mark rendered from the bundled app icon asset.
class SpendWiseLogo extends StatelessWidget {
  const SpendWiseLogo({super.key, this.size = 40, this.borderRadius});

  final double size;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? (size * 0.24);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        'assets/images/spendwise_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: 'SpendWise logo',
      ),
    );
  }
}

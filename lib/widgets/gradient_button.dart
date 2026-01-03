import 'package:flutter/material.dart';
import 'package:mapsreimagined/theme.dart';

class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Gradient gradient;
  final EdgeInsets padding;

  const GradientButton({super.key, required this.label, this.icon, this.onPressed, this.gradient = AppGradients.primary, this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14)});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(14)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: Padding(
            padding: padding,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) Icon(icon, color: colors.onPrimary, size: 18),
              if (icon != null) const SizedBox(width: 8),
              Text(label, style: Theme.of(context).textTheme.labelLarge!.withColor(colors.onPrimary)),
            ]),
          ),
        ),
      ),
    );
  }
}

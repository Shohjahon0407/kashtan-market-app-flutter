import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';

/// A single accessible action, with a count that is also read by screen readers.
class BadgedIconButton extends StatelessWidget {
  const BadgedIconButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.count = 0,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final int count;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: AppSizes.touchTarget,
    child: Stack(
      fit: StackFit.expand,
      children: [
        IconButton(
          tooltip: count > 0 ? '$label, $count' : label,
          onPressed: onPressed,
          style: ButtonStyle(
            overlayColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.focused)
                  ? Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.12)
                  : null,
            ),
          ),
          icon: Icon(icon),
        ),
        if (count > 0)
          PositionedDirectional(
            top: 0,
            end: 0,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Badge.count(count: count, maxCount: 99),
              ),
            ),
          ),
      ],
    ),
  );
}

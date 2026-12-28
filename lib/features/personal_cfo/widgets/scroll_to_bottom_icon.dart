import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stack_money/core/constants/app_sizes.dart';
import 'package:stack_money/core/theme/theme.dart';
import 'package:stack_money/core/widgets/glassmorphism_effect.dart';

class ScrollToBottomIcon extends StatelessWidget {
  final ValueListenable<bool> isAtBottom;
  final VoidCallback onTap;

  const ScrollToBottomIcon({
    required this.isAtBottom,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isAtBottom,
      builder: (_, isAtBottom, child) {
        final isVisible = !isAtBottom;

        return IgnorePointer(
          ignoring: !isVisible,
          child: AnimatedScale(
            scale: isVisible ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 300),
            curve: isVisible ? Curves.easeOutBack : Curves.easeIn,
            child: AnimatedOpacity(
              opacity: isVisible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 300),
              child: child,
            ),
          ),
        );
      },
      child: GlassmorphismEffect(
        borderRadius: AppSizes.x20,
        borderWidth: AppSizes.min,
        containerHeight: AppSizes.x20,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSizes.x20),
          highlightColor: StackMoneyTheme.cyanNeon.withValues(alpha: 0.1),
          splashColor: StackMoneyTheme.cyanNeon.withValues(alpha: 0.15),
          child: SizedBox.square(
            dimension: AppSizes.x10,
            child: Icon(
              Icons.arrow_downward_outlined,
              color: StackMoneyTheme.mutedGrey,
              size: AppSizes.x10,
            ),
          ),
        ),
      ),
    );
  }
}

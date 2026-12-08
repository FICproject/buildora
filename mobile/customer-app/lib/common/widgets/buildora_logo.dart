import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// BUILDORA 60 brand lockup matching the Customer Website header & footer badge mark.
class BuildoraLogo extends StatelessWidget {
  final bool darkBackground;
  final double markSize;
  final bool showTagline;
  final bool stackWordmarkBelow;

  const BuildoraLogo({
    super.key,
    this.darkBackground = false,
    this.markSize = 32,
    this.showTagline = false,
    this.stackWordmarkBelow = false,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = darkBackground ? Colors.white : AppColors.brandBlue900;
    final markBg =
        darkBackground ? AppColors.brandBlue600 : AppColors.brandBlue900;

    final badge = Container(
      width: markSize,
      height: markSize,
      decoration: BoxDecoration(
        color: markBg,
        borderRadius: BorderRadius.circular(markSize * 0.28),
      ),
      alignment: Alignment.center,
      child: Text(
        'B',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: markSize * 0.54,
          height: 1,
        ),
      ),
    );

    final baseFont = DefaultTextStyle.of(context).style.fontFamily;
    final wordmark = RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(
          fontFamily: baseFont,
          fontSize: stackWordmarkBelow ? markSize * 0.46 : markSize * 0.5,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.4,
          color: textColor,
        ),
        children: const [
          TextSpan(text: 'BUILDORA '),
          TextSpan(
            text: '60',
            style: TextStyle(color: AppColors.brandOrange500),
          ),
        ],
      ),
    );

    if (stackWordmarkBelow) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          badge,
          const SizedBox(height: 10),
          wordmark,
        ],
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          badge,
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              wordmark,
              if (showTagline)
                Text(
                  'Materials in 60 Mins',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: darkBackground
                        ? Colors.white.withValues(alpha: 0.78)
                        : AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

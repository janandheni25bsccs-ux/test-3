import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The CalendarCraft app icon: a gradient tile with a calendar and a spark.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36, this.radius = 12});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final iconSize = size * 0.5;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: Brand.primaryGradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Brand.indigo.withValues(alpha: 0.35),
            blurRadius: size * 0.45,
            offset: Offset(0, size * 0.18),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(top: size * 0.05),
            child: Icon(
              Icons.calendar_today_rounded,
              size: iconSize,
              color: Colors.white,
            ),
          ),
          Positioned(
            top: size * 0.17,
            right: size * 0.15,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: size * 0.28,
              color: const Color(0xFFFFE1B8),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wordmark combining a geometric sans with an editorial italic serif.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.color = Colors.white,
    this.accentColor,
    this.fontSize = 18,
  });

  final Color color;
  final Color? accentColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Calendar',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: color,
            ),
          ),
          TextSpan(
            text: 'Craft',
            style: TextStyle(
              fontFamily: 'InstrumentSerif',
              fontStyle: FontStyle.italic,
              fontSize: fontSize * 1.2,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.1,
              color: accentColor ?? color,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

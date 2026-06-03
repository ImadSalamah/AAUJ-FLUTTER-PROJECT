import 'package:flutter/material.dart';

class DashboardHeaderBrandBackground extends StatelessWidget {
  final BorderRadius borderRadius;

  const DashboardHeaderBrandBackground({
    super.key,
    this.borderRadius = BorderRadius.zero,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    const double maxHeight = 320;
    final double height = (width * 0.25).clamp(0.0, maxHeight);

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Image.asset(
          'lib/assets/DEN-B.jpeg',
          fit: BoxFit.contain,
          width: double.infinity,
          height: height,
          errorBuilder: (context, error, stackTrace) {
            return Container(color: Colors.grey.shade300);
          },
        ),
      ),
    );
  }
}

class DashboardBrandFooter extends StatelessWidget {
  final double widthFactor;
  final double topMargin;

  const DashboardBrandFooter({
    super.key,
    this.widthFactor = 0.75,
    this.topMargin = 40,
  });

  @override
  Widget build(BuildContext context) {
    const maroonColor = Color(0xFF6A1B3D);

    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        margin: EdgeInsets.only(top: topMargin),
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          border: Border(
            top: BorderSide(color: Colors.grey.shade300, width: 1),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isSmallScreen = constraints.maxWidth < 420;

            return Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 26,
              runSpacing: 16,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border.all(color: maroonColor, width: 1.8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'عِلمٌ بِلا حُدود',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontSize: 28,
                      color: Color(0xFFCC0000),
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Cairo',
                      letterSpacing: 1.5,
                      height: 1.2,
                    ),
                  ),
                ),
                Image.asset(
                  'assets/leader-logo.png',
                  height: isSmallScreen ? 72 : 96,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Text(
                      'AAUP Dental Clinics',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
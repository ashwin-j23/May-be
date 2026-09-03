import 'package:flutter/material.dart';

class AppShapes {
  static const double radiusExtraSmall = 4.0;
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;
  static const double radiusExtraLarge = 24.0;
  static const double radiusFull = 9999.0;

  static const BorderRadius borderRadiusExtraSmall = BorderRadius.all(
    Radius.circular(radiusExtraSmall),
  );
  static const BorderRadius borderRadiusSmall = BorderRadius.all(
    Radius.circular(radiusSmall),
  );
  static const BorderRadius borderRadiusMedium = BorderRadius.all(
    Radius.circular(radiusMedium),
  );
  static const BorderRadius borderRadiusLarge = BorderRadius.all(
    Radius.circular(radiusLarge),
  );
  static const BorderRadius borderRadiusExtraLarge = BorderRadius.all(
    Radius.circular(radiusExtraLarge),
  );
  static const BorderRadius borderRadiusFull = BorderRadius.all(
    Radius.circular(radiusFull),
  );

  static RoundedRectangleBorder cardShape() {
    return RoundedRectangleBorder(
      borderRadius: borderRadiusLarge,
      side: const BorderSide(width: 1, color: Color(0x1A000000)),
    );
  }

  static RoundedRectangleBorder buttonShape() {
    return RoundedRectangleBorder(
      borderRadius: borderRadiusExtraLarge,
    );
  }

  static RoundedRectangleBorder inputShape() {
    return RoundedRectangleBorder(borderRadius: borderRadiusMedium);
  }

  static RoundedRectangleBorder sheetShape() {
    return const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    );
  }

  static RoundedRectangleBorder dialogShape() {
    return RoundedRectangleBorder(borderRadius: borderRadiusLarge);
  }

  static RoundedRectangleBorder chipShape() {
    return RoundedRectangleBorder(borderRadius: borderRadiusFull);
  }

  static BlurStyle blurStyleForMood(String mood) {
    switch (mood.toLowerCase()) {
      case 'dark':
        return BlurStyle.outer;
      case 'calm':
        return BlurStyle.normal;
      case 'romantic':
        return BlurStyle.normal;
      default:
        return BlurStyle.normal;
    }
  }
}

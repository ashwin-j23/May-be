import 'package:flutter/material.dart';

class AppMotion {
  static const Duration instant = Duration(milliseconds: 50);
  static const Duration short = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration long = Duration(milliseconds: 500);
  static const Duration extraLong = Duration(milliseconds: 700);

  static const Curve standard = Curves.easeInOut;
  static const Curve emphasized = Curves.easeInOutCubic;
  static const Curve emphasizedDecelerate = Curves.easeOutCubic;
  static const Curve emphasizedAccelerate = Curves.easeInCubic;
  static const Curve decelerate = Curves.easeOut;
  static const Curve accelerate = Curves.easeIn;

  static AnimationController createController(
    TickerProvider vsync, {
    Duration duration = medium,
    bool repeat = false,
  }) {
    final controller = AnimationController(vsync: vsync, duration: duration);
    if (repeat) {
      controller.repeat();
    }
    return controller;
  }

  static Tween<double> scaleTween(double begin, double end) {
    return Tween<double>(begin: begin, end: end);
  }

  static Tween<Offset> slideTween(Offset begin, Offset end) {
    return Tween<Offset>(begin: begin, end: end);
  }

  static Tween<double> fadeTween(double begin, double end) {
    return Tween<double>(begin: begin, end: end);
  }

  static Animation<double> curvedAnimation(
    AnimationController controller,
    Curve curve,
  ) {
    return CurvedAnimation(parent: controller, curve: curve);
  }

  static double scaleBySpeed(double base, double speed) {
    return (base / speed).clamp(50.0, 1000.0);
  }
}

import 'package:flutter/material.dart';

class AppSpacing {
  static const double _unit = 4.0;

  static const double space1 = _unit * 1;
  static const double space2 = _unit * 2;
  static const double space3 = _unit * 3;
  static const double space4 = _unit * 4;
  static const double space5 = _unit * 5;
  static const double space6 = _unit * 6;
  static const double space7 = _unit * 7;
  static const double space8 = _unit * 8;
  static const double space9 = _unit * 9;
  static const double space10 = _unit * 10;
  static const double space12 = _unit * 12;
  static const double space16 = _unit * 16;

  static EdgeInsetsGeometry padding({double? all}) {
    if (all != null) return EdgeInsets.all(all);
    return EdgeInsets.zero;
  }

  static EdgeInsetsGeometry paddingHorizontal(double value) {
    return EdgeInsets.symmetric(horizontal: value);
  }

  static EdgeInsetsGeometry paddingVertical(double value) {
    return EdgeInsets.symmetric(vertical: value);
  }

  static EdgeInsetsGeometry paddingAll({
    double horizontal = space4,
    double vertical = space4,
  }) {
    return EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical);
  }

  static EdgeInsetsGeometry paddingOnly({
    double left = 0,
    double top = 0,
    double right = 0,
    double bottom = 0,
  }) {
    return EdgeInsets.only(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
    );
  }

  static EdgeInsetsGeometry screenPadding(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final horizontal = mediaQuery.size.width > 840 ? space12 : space6;
    return EdgeInsets.symmetric(horizontal: horizontal, vertical: space6);
  }

  static SizedBox height(double value) => SizedBox(height: value);
  static SizedBox width(double value) => SizedBox(width: value);

  static Gap gap(double value) => Gap(value);
}

class Gap extends StatelessWidget {
  final double size;
  const Gap(this.size, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(height: size, width: size);
}

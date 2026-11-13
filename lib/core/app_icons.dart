import 'package:flutter/widgets.dart';

// The Iconly icon set (https://iconly.io), drawn from the fonts the `iconly`
// package ships. Its own Dart classes extend `IconData`, which Flutter has
// since made final, so they no longer compile: the icons are declared here
// instead, with the same names and code points, as plain `IconData`.
//
// Only the icons the app uses are listed; add more from the package's
// lib/src/iconly_light.dart and iconly_bold.dart (same names, same codes).
// ignore_for_file: constant_identifier_names

/// Iconly light: outlined, for idle states.
abstract final class IconlyLight {
  static const IconData arrow_left = IconData(
    0xe907,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData arrow_left_2 = IconData(
    0xe908,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData arrow_right = IconData(
    0xe90c,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData arrow_right_2 = IconData(
    0xe90d,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData bag = IconData(
    0xe916,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData calendar = IconData(
    0xe91a,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData chat = IconData(
    0xe922,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData danger = IconData(
    0xe924,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData delete = IconData(
    0xe925,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData discovery = IconData(
    0xe927,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData document = IconData(
    0xe928,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData edit = IconData(
    0xe92a,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData heart = IconData(
    0xe931,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData home = IconData(
    0xe933,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData info_circle = IconData(
    0xe936,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData location = IconData(
    0xe938,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData lock = IconData(
    0xe939,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData message = IconData(
    0xe93c,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData notification = IconData(
    0xe93f,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData paper = IconData(
    0xe940,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData profile = IconData(
    0xe949,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData search = IconData(
    0xe94b,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData setting = IconData(
    0xe94d,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData time_circle = IconData(
    0xe956,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
  static const IconData wallet = IconData(
    0xe962,
    fontFamily: 'IconlyLight',
    fontPackage: 'iconly',
  );
}

/// Iconly bold: filled, for selected states.
abstract final class IconlyBold {
  static const IconData danger = IconData(
    0xe924,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData info_circle = IconData(
    0xe936,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData activity = IconData(
    0xe900,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData bag = IconData(
    0xe916,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData heart = IconData(
    0xe931,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData home = IconData(
    0xe933,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData location = IconData(
    0xe938,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData profile = IconData(
    0xe949,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData tick_square = IconData(
    0xe953,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
  static const IconData time_circle = IconData(
    0xe956,
    fontFamily: 'IconlyBold',
    fontPackage: 'iconly',
  );
}

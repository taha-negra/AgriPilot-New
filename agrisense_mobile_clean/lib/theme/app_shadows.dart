import 'package:flutter/material.dart';

/// Les surfaces posées dans la page se distinguent par un filet, pas par une
/// ombre. Seuls les éléments qui flottent (sur une carte, par exemple) en ont.
class AppShadows {
  AppShadows._();

  static const none = <BoxShadow>[];
  static const xs = none;
  static const sm = none;
  static const md = none;
  static const inner = none;
  static const colored = none;

  static const lg = <BoxShadow>[
    BoxShadow(color: Color(0x2916241E), blurRadius: 14, offset: Offset(0, 4)),
  ];
  static const xl = lg;
}

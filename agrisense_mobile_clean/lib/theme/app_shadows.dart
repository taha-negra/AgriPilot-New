import 'package:flutter/material.dart';

class AppShadows {
  AppShadows._();

  static const none = <BoxShadow>[];

  static const xs = <BoxShadow>[
    BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1)),
  ];

  static const sm = <BoxShadow>[
    BoxShadow(color: Color(0x0D000000), blurRadius: 4, offset: Offset(0, 2)),
  ];

  static const md = <BoxShadow>[
    BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static const lg = <BoxShadow>[
    BoxShadow(color: Color(0x1A000000), blurRadius: 24, offset: Offset(0, 12)),
  ];

  static const xl = <BoxShadow>[
    BoxShadow(color: Color(0x21000000), blurRadius: 32, offset: Offset(0, 16)),
  ];

  static const inner = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 4,
      offset: Offset(0, 2),
      spreadRadius: -2,
    ),
  ];

  static const colored = <BoxShadow>[
    BoxShadow(color: Color(0x3312A36F), blurRadius: 16, offset: Offset(0, 8)),
  ];
}

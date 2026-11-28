import 'package:flutter/material.dart';

class AppShadows {
  AppShadows._();

  static const List<BoxShadow> soft = <BoxShadow>[
    BoxShadow(color: Color(0x14004D20), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: Color(0x1A17351F), blurRadius: 16, offset: Offset(0, 6)),
  ];
}

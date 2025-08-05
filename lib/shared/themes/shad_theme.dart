import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

final lightShadTheme = ShadThemeData(
  brightness: Brightness.light,
  colorScheme: const ShadSlateColorScheme.light(background: Color(0xFFf9fafb)),
  primaryButtonTheme: const ShadButtonTheme(
    backgroundColor: Color(0xFF2563eb),
    foregroundColor: Color(0xFFFFFFFF),
  ),
);

final darkShadTheme = ShadThemeData(
  brightness: Brightness.dark,
  colorScheme: const ShadSlateColorScheme.dark(background: Color(0xFF111827)),
  primaryButtonTheme: const ShadButtonTheme(
    backgroundColor: Color(0xFFdbeafe),
    foregroundColor: Color(0xFF000000),
  ),
);

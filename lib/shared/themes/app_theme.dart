import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTheme {
  static ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: AppColors.blue600,
    scaffoldBackgroundColor: AppColors.gray50,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.white,
      iconTheme: IconThemeData(color: AppColors.gray900),
      titleTextStyle: TextStyle(color: AppColors.gray900, fontSize: 20),
    ),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: AppColors.gray700),
      bodyMedium: TextStyle(color: AppColors.gray600),
    ),
    colorScheme: const ColorScheme.light(
      primary: AppColors.blue600,
      secondary: AppColors.indigo100,
      surface: AppColors.white,
    ),
  );

  static ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: AppColors.blue100,
    scaffoldBackgroundColor: AppColors.gray900,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.gray800,
      iconTheme: IconThemeData(color: AppColors.gray50),
      titleTextStyle: TextStyle(color: AppColors.gray50, fontSize: 20),
    ),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: AppColors.gray100),
      bodyMedium: TextStyle(color: AppColors.gray400),
    ),
    colorScheme: const ColorScheme.dark(
      primary: AppColors.blue100,
      secondary: AppColors.indigo100,
      surface: AppColors.gray800,
    ),
  );
}

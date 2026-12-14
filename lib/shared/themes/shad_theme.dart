import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

enum StitchColor {
  primary(0xFF004AC6, 0xFFB4C5FF),
  onPrimary(0xFFFFFFFF, 0xFF002A78),
  primaryContainer(0xFF2563EB, 0xFF2563EB),
  onPrimaryContainer(0xFFEEEFFF, 0xFFEEEFFF),
  secondary(0xFF495C95, 0xFFB4C5FF),
  onSecondary(0xFFFFFFFF, 0xFF182D63),
  secondaryContainer(0xFFDBE1FF, 0xFF33467E),
  onSecondaryContainer(0xFF182D63, 0xFFDBE1FF),
  tertiary(0xFF943700, 0xFFFFB596),
  onTertiary(0xFFFFFFFF, 0xFF581E00),
  tertiaryContainer(0xFFFFDBCD, 0xFF7D2D00),
  onTertiaryContainer(0xFF360F00, 0xFFFFDBCD),
  success(0xFF0E7C4B, 0xFF6EE7B7),
  onSuccess(0xFFFFFFFF, 0xFF003822),
  successContainer(0xFFD1FAE5, 0xFF065F46),
  onSuccessContainer(0xFF064E3B, 0xFFD1FAE5),
  warning(0xFFB45309, 0xFFFCD34D),
  onWarning(0xFFFFFFFF, 0xFF451A03),
  warningContainer(0xFFFEF3C7, 0xFF78350F),
  onWarningContainer(0xFF78350F, 0xFFFEF3C7),
  error(0xFFBA1A1A, 0xFFFFB4AB),
  onError(0xFFFFFFFF, 0xFF690005),
  errorContainer(0xFFFFDAD6, 0xFF93000A),
  onErrorContainer(0xFF93000A, 0xFFFFDAD6),
  background(0xFFFAF8FF, 0xFF11131B),
  onBackground(0xFF191B23, 0xFFE1E2ED),
  surface(0xFFFAF8FF, 0xFF11131B),
  surfaceDim(0xFFD9D9E5, 0xFF11131B),
  surfaceBright(0xFFFFFFFF, 0xFF373942),
  surfaceContainerLowest(0xFFFFFFFF, 0xFF0C0E16),
  surfaceContainerLow(0xFFF3F3FE, 0xFF191B23),
  surfaceContainer(0xFFEDEDF9, 0xFF1D1F27),
  surfaceContainerHigh(0xFFE7E7F3, 0xFF282A32),
  surfaceContainerHighest(0xFFE1E2ED, 0xFF32343D),
  onSurface(0xFF191B23, 0xFFE1E2ED),
  surfaceVariant(0xFFDFE1F4, 0xFF434655),
  onSurfaceVariant(0xFF434655, 0xFFC3C6D7),
  outline(0xFF737686, 0xFF8D90A0),
  outlineVariant(0xFFC3C6D7, 0xFF434655),
  inverseSurface(0xFF2E3039, 0xFFE1E2ED),
  inverseOnSurface(0xFFF0F0FB, 0xFF2E3039),
  inversePrimary(0xFFB4C5FF, 0xFF0053DB);

  const StitchColor(this._light, this._dark);

  final int _light;
  final int _dark;

  Color get light => Color(_light);
  Color get dark => Color(_dark);
}

class StitchPalette extends ThemeExtension<StitchPalette> {
  StitchPalette._(Map<StitchColor, Color> colors, this.brightness)
    : _colors = Map.unmodifiable(colors);

  factory StitchPalette(Brightness brightness) => StitchPalette._({
    for (final role in StitchColor.values)
      role: brightness == Brightness.light ? role.light : role.dark,
  }, brightness);

  static StitchPalette of(BuildContext context) =>
      Theme.of(context).extension<StitchPalette>()!;

  final Map<StitchColor, Color> _colors;
  final Brightness brightness;

  Color operator [](StitchColor role) => _colors[role]!;

  @override
  StitchPalette copyWith() => this;

  @override
  StitchPalette lerp(StitchPalette? other, double t) {
    if (other == null) return this;
    return StitchPalette._({
      for (final role in StitchColor.values)
        role: Color.lerp(this[role], other[role], t)!,
    }, t < 0.5 ? brightness : other.brightness);
  }
}

abstract final class StitchSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
  static const double touchTarget = xxxl;
  static const double authFormWidth = 390;
  static const double icon = 20;
  static const double navIcon = 22;
  static const double navigationMaxWidth = 480;
  static const double divider = 1;
  static const double badgeDot = 8;
}

abstract final class StitchRadius {
  static const sm = BorderRadius.all(Radius.circular(8));
  static const md = BorderRadius.all(Radius.circular(12));
  static const lg = BorderRadius.all(Radius.circular(16));
  static const xl = BorderRadius.all(Radius.circular(24));
  static const full = BorderRadius.all(Radius.circular(9999));
}

abstract final class StitchMotion {
  static const stateChange = Duration(milliseconds: 100);
  static const toggleSlide = Duration(milliseconds: 180);
  static const sheetSnap = Duration(milliseconds: 280);
  static const navigationSlide = Duration(milliseconds: 280);
  static const confirmationReveal = Duration(milliseconds: 320);
  static const stateCurve = Cubic(0, 0, 0.58, 1);
  static const slideCurve = Cubic(0.2, 0, 0, 1);

  static Duration duration(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

abstract final class StitchText {
  static const displayFamily = 'Plus Jakarta Sans';
  static const bodyFamily = 'Instrument Sans';
  static const monoFamily = 'Source Code Pro';

  static final displayLg = _style(displayFamily, 36, 44, -0.5, FontWeight.w700);
  static final displayMobile = _style(
    displayFamily,
    30,
    36,
    -0.4,
    FontWeight.w700,
  );
  static final headlineLg = _style(
    displayFamily,
    28,
    34,
    -0.3,
    FontWeight.w700,
  );
  static final headlineMd = _style(
    displayFamily,
    22,
    28,
    -0.2,
    FontWeight.w700,
  );
  static final titleLg = _style(displayFamily, 18, 24, -0.1, FontWeight.w600);
  static final titleMd = _style(displayFamily, 16, 22, 0, FontWeight.w600);
  static final bodyLg = _style(bodyFamily, 16, 24, 0, FontWeight.w400);
  static final bodyMd = _style(bodyFamily, 14, 20, 0, FontWeight.w400);
  static final labelLg = _style(bodyFamily, 14, 20, 0.1, FontWeight.w600);
  static final labelMd = _style(bodyFamily, 12, 16, 0.2, FontWeight.w600);
  static final caption = _style(bodyFamily, 11, 14, 0.2, FontWeight.w500);
  static final monoMd = _style(monoFamily, 14, 20, 0.4, FontWeight.w600);

  static TextStyle _style(
    String family,
    double size,
    double lineHeight,
    double spacing,
    FontWeight weight,
  ) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: lineHeight / size,
    letterSpacing: spacing,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
  );
}

final lightShadTheme = _buildTheme(Brightness.light);
final darkShadTheme = _buildTheme(Brightness.dark);

ShadThemeData _buildTheme(Brightness brightness) {
  final palette = StitchPalette(brightness);
  final primary = palette[StitchColor.primary];
  final border = palette[StitchColor.outlineVariant];
  final card = palette[StitchColor.surfaceContainerLowest];
  final foreground = palette[StitchColor.onSurface];
  final mutedForeground = palette[StitchColor.onSurfaceVariant];

  return ShadThemeData(
    brightness: brightness,
    extensions: [palette],
    radius: StitchRadius.md,
    colorScheme: ShadColorScheme(
      background: palette[StitchColor.background],
      foreground: palette[StitchColor.onBackground],
      card: card,
      cardForeground: foreground,
      popover: palette[StitchColor.surfaceContainerHigh],
      popoverForeground: foreground,
      primary: primary,
      primaryForeground: palette[StitchColor.onPrimary],
      secondary: palette[StitchColor.secondary],
      secondaryForeground: palette[StitchColor.onSecondary],
      muted: palette[StitchColor.surfaceContainer],
      mutedForeground: mutedForeground,
      accent: palette[StitchColor.secondaryContainer],
      accentForeground: palette[StitchColor.onSecondaryContainer],
      destructive: palette[StitchColor.error],
      destructiveForeground: palette[StitchColor.onError],
      border: border,
      input: palette[StitchColor.outline],
      ring: primary,
      selection: palette[StitchColor.primaryContainer].withValues(alpha: 0.22),
    ),
    textTheme: ShadTextTheme(
      family: StitchText.bodyFamily,
      h1Large: StitchText.displayLg,
      h1: StitchText.displayMobile,
      h2: StitchText.headlineLg,
      h3: StitchText.headlineMd,
      h4: StitchText.titleLg,
      lead: StitchText.bodyLg,
      p: StitchText.bodyMd,
      small: StitchText.labelMd,
      muted: StitchText.bodyMd.copyWith(color: mutedForeground),
    ),
    primaryButtonTheme: ShadButtonTheme(
      backgroundColor: primary,
      foregroundColor: palette[StitchColor.onPrimary],
    ),
    secondaryButtonTheme: ShadButtonTheme(
      backgroundColor: brightness == Brightness.light
          ? card
          : palette[StitchColor.surfaceContainerLow],
      foregroundColor: primary,
      decoration: ShadDecoration(
        border: ShadBorder.all(color: border, radius: StitchRadius.md),
      ),
    ),
    inputTheme: ShadInputTheme(
      constraints: const BoxConstraints(minHeight: StitchSpace.touchTarget),
      padding: const EdgeInsets.symmetric(horizontal: StitchSpace.md),
      style: StitchText.bodyMd.copyWith(color: foreground),
      placeholderStyle: StitchText.bodyMd.copyWith(color: mutedForeground),
    ),
    cardTheme: ShadCardTheme(
      radius: StitchRadius.md,
      padding: const EdgeInsets.all(StitchSpace.md),
      backgroundColor: brightness == Brightness.light
          ? card
          : palette[StitchColor.surfaceContainer],
      border: Border.all(color: border),
    ),
  );
}

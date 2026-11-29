import 'package:flutter/material.dart';

/// Tokens visuais do Story Generator.
///
/// Inspirados na linguagem dos apps profissionais do macOS: superfícies
/// translúcidas em camadas, bordas de 1 px quase invisíveis, um único acento
/// azul e tipografia compacta (13 px como corpo).
@immutable
class SgColors extends ThemeExtension<SgColors> {
  const SgColors({
    required this.brightness,
    required this.windowBackground,
    required this.sidebar,
    required this.panel,
    required this.panelRaised,
    required this.control,
    required this.controlHover,
    required this.controlPressed,
    required this.border,
    required this.borderStrong,
    required this.separator,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentHover,
    required this.onAccent,
    required this.selection,
    required this.danger,
    required this.success,
    required this.warning,
    required this.canvasBackdrop,
    required this.shadow,
    required this.trackImage,
    required this.trackOverlay,
    required this.trackAudio,
  });

  final Brightness brightness;
  final Color windowBackground;
  final Color sidebar;
  final Color panel;
  final Color panelRaised;
  final Color control;
  final Color controlHover;
  final Color controlPressed;
  final Color border;
  final Color borderStrong;
  final Color separator;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentHover;
  final Color onAccent;
  final Color selection;
  final Color danger;
  final Color success;
  final Color warning;
  final Color canvasBackdrop;
  final Color shadow;
  final Color trackImage;
  final Color trackOverlay;
  final Color trackAudio;

  bool get isDark => brightness == Brightness.dark;

  /// [translucent] = a janela tem efeito Mica por trás; os fundos ficam
  /// parcialmente transparentes para deixá-lo aparecer.
  static SgColors dark({bool translucent = false}) => SgColors(
    brightness: Brightness.dark,
    windowBackground: translucent
        ? const Color(0xB31C1C1E)
        : const Color(0xFF1C1C1E),
    sidebar: const Color(0x0DFFFFFF),
    panel: const Color(0x0AFFFFFF),
    panelRaised: const Color(0xFF2C2C2E),
    control: const Color(0x14FFFFFF),
    controlHover: const Color(0x1FFFFFFF),
    controlPressed: const Color(0x29FFFFFF),
    border: const Color(0x14FFFFFF),
    borderStrong: const Color(0x24FFFFFF),
    separator: const Color(0x1AFFFFFF),
    textPrimary: const Color(0xFFF5F5F7),
    textSecondary: const Color(0xFFA1A1A6),
    textTertiary: const Color(0xFF6E6E73),
    accent: const Color(0xFF0A84FF),
    accentHover: const Color(0xFF409CFF),
    onAccent: Colors.white,
    selection: const Color(0x400A84FF),
    danger: const Color(0xFFFF453A),
    success: const Color(0xFF30D158),
    warning: const Color(0xFFFFD60A),
    canvasBackdrop: const Color(0xFF0E0E10),
    shadow: const Color(0x66000000),
    trackImage: const Color(0xFF5E5CE6),
    trackOverlay: const Color(0xFFFF9F0A),
    trackAudio: const Color(0xFF30D158),
  );

  static SgColors light({bool translucent = false}) => SgColors(
    brightness: Brightness.light,
    windowBackground: translucent
        ? const Color(0xC7F5F5F7)
        : const Color(0xFFF5F5F7),
    sidebar: const Color(0x08000000),
    panel: const Color(0x06000000),
    panelRaised: const Color(0xFFFFFFFF),
    control: const Color(0x0D000000),
    controlHover: const Color(0x14000000),
    controlPressed: const Color(0x1F000000),
    border: const Color(0x14000000),
    borderStrong: const Color(0x24000000),
    separator: const Color(0x14000000),
    textPrimary: const Color(0xFF1D1D1F),
    textSecondary: const Color(0xFF6E6E73),
    textTertiary: const Color(0xFFA1A1A6),
    accent: const Color(0xFF007AFF),
    accentHover: const Color(0xFF0066D6),
    onAccent: Colors.white,
    selection: const Color(0x33007AFF),
    danger: const Color(0xFFFF3B30),
    success: const Color(0xFF28A745),
    warning: const Color(0xFFFF9500),
    canvasBackdrop: const Color(0xFFE5E5EA),
    shadow: const Color(0x26000000),
    trackImage: const Color(0xFF5856D6),
    trackOverlay: const Color(0xFFFF9500),
    trackAudio: const Color(0xFF34C759),
  );

  @override
  SgColors copyWith() => this;

  @override
  SgColors lerp(ThemeExtension<SgColors>? other, double t) {
    if (other is! SgColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return SgColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      windowBackground: l(windowBackground, other.windowBackground),
      sidebar: l(sidebar, other.sidebar),
      panel: l(panel, other.panel),
      panelRaised: l(panelRaised, other.panelRaised),
      control: l(control, other.control),
      controlHover: l(controlHover, other.controlHover),
      controlPressed: l(controlPressed, other.controlPressed),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      separator: l(separator, other.separator),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textTertiary: l(textTertiary, other.textTertiary),
      accent: l(accent, other.accent),
      accentHover: l(accentHover, other.accentHover),
      onAccent: l(onAccent, other.onAccent),
      selection: l(selection, other.selection),
      danger: l(danger, other.danger),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      canvasBackdrop: l(canvasBackdrop, other.canvasBackdrop),
      shadow: l(shadow, other.shadow),
      trackImage: l(trackImage, other.trackImage),
      trackOverlay: l(trackOverlay, other.trackOverlay),
      trackAudio: l(trackAudio, other.trackAudio),
    );
  }
}

/// Raios, espaçamentos e durações.
abstract final class SgMetrics {
  static const double radiusSmall = 6;
  static const double radius = 8;
  static const double radiusLarge = 12;
  static const double radiusXL = 16;

  static const double titleBarHeight = 52;
  static const double sidebarWidth = 260;
  static const double inspectorWidth = 300;
  static const double timelineHeight = 196;
  static const double controlHeight = 28;

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration medium = Duration(milliseconds: 220);
  static const Curve curve = Curves.easeOutCubic;
}

/// Escala tipográfica (Inter, compacta como a do macOS).
abstract final class SgText {
  static const String family = 'Inter';

  static TextStyle largeTitle(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    color: c.textPrimary,
  );

  static TextStyle title(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    color: c.textPrimary,
  );

  static TextStyle headline(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: c.textPrimary,
  );

  static TextStyle body(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    color: c.textPrimary,
  );

  static TextStyle secondary(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: c.textSecondary,
  );

  static TextStyle caption(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: c.textTertiary,
  );

  /// Rótulo de seção, como "IMAGENS" na barra lateral do Finder.
  static TextStyle sectionLabel(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.4,
    color: c.textTertiary,
  );

  /// Números alinhados (timecode).
  static TextStyle mono(SgColors c) => TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: c.textSecondary,
  );
}

extension SgThemeContext on BuildContext {
  SgColors get sg => Theme.of(this).extension<SgColors>()!;
}

ThemeData buildSgTheme(SgColors c) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: c.accent,
        brightness: c.brightness,
      ).copyWith(
        primary: c.accent,
        onPrimary: c.onAccent,
        surface: c.panelRaised,
        onSurface: c.textPrimary,
        error: c.danger,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: c.brightness,
    colorScheme: scheme,
    fontFamily: SgText.family,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    // Sem ondulações de Material: o macOS usa realce sutil.
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    focusColor: c.selection,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accent,
      selectionColor: c.selection,
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 600),
      textStyle: SgText.secondary(c).copyWith(color: c.textPrimary),
      decoration: BoxDecoration(
        color: c.panelRaised,
        borderRadius: BorderRadius.circular(SgMetrics.radiusSmall),
        border: Border.all(color: c.borderStrong, width: 0.5),
        boxShadow: [BoxShadow(color: c.shadow, blurRadius: 12)],
      ),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.all(6),
      radius: const Radius.circular(3),
      thumbColor: WidgetStateProperty.all(c.borderStrong),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStateProperty.all(c.panelRaised),
        surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
        shadowColor: WidgetStateProperty.all(c.shadow),
        elevation: WidgetStateProperty.all(12),
        padding: WidgetStateProperty.all(const EdgeInsets.all(5)),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SgMetrics.radius + 2),
            side: BorderSide(color: c.borderStrong, width: 0.5),
          ),
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        minimumSize: WidgetStateProperty.all(const Size(200, 28)),
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: 10),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SgMetrics.radiusSmall - 1),
          ),
        ),
        textStyle: WidgetStateProperty.all(SgText.body(c)),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.hovered) ? c.onAccent : c.textPrimary,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.hovered) ? c.onAccent : c.textSecondary,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.hovered) ? c.accent : Colors.transparent,
        ),
        overlayColor: WidgetStateProperty.all(Colors.transparent),
      ),
    ),
    extensions: [c],
  );
}

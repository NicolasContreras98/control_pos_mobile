// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

class AccentPreset {
  final String id;
  final String nombre;
  final Color color;

  const AccentPreset({
    required this.id,
    required this.nombre,
    required this.color,
  });
}

class AppTheme {
  static const int defaultAccentValue = 0xFFE65100;

  static const List<AccentPreset> accentPresets = [
    AccentPreset(id: 'rojo_rubi', nombre: 'Rojo Rubí', color: Color(0xFFB71C1C)),
    AccentPreset(id: 'carmesi', nombre: 'Rojo Carmesí', color: Color(0xFFD32F2F)),
    AccentPreset(id: 'coral', nombre: 'Coral Intenso', color: Color(0xFFE64A19)),
    AccentPreset(id: 'naranja_bermellon', nombre: 'Naranja Bermellón', color: Color(0xFFE65100)),
    AccentPreset(id: 'naranja', nombre: 'Naranja Vibrante', color: Color(0xFFEF6C00)),
    AccentPreset(id: 'ambar', nombre: 'Ámbar', color: Color(0xFFF57F17)),
    AccentPreset(id: 'amarillo_oro', nombre: 'Amarillo Oro', color: Color(0xFFFBC02D)),
    AccentPreset(id: 'lima', nombre: 'Verde Lima', color: Color(0xFF689F38)),
    AccentPreset(id: 'esmeralda', nombre: 'Verde Esmeralda', color: Color(0xFF2E7D32)),
    AccentPreset(id: 'bosque', nombre: 'Verde Bosque', color: Color(0xFF1B5E20)),
    AccentPreset(id: 'menta', nombre: 'Verde Menta', color: Color(0xFF00796B)),
    AccentPreset(id: 'turquesa', nombre: 'Turquesa', color: Color(0xFF00838F)),
    AccentPreset(id: 'cian', nombre: 'Cian', color: Color(0xFF0097A7)),
    AccentPreset(id: 'celeste', nombre: 'Celeste', color: Color(0xFF0288D1)),
    AccentPreset(id: 'cobalto', nombre: 'Azul Cobalto', color: Color(0xFF1565C0)),
    AccentPreset(id: 'marino', nombre: 'Azul Marino', color: Color(0xFF0D47A1)),
    AccentPreset(id: 'indigo', nombre: 'Índigo', color: Color(0xFF3949AB)),
    AccentPreset(id: 'violeta', nombre: 'Violeta', color: Color(0xFF5E35B1)),
    AccentPreset(id: 'purpura', nombre: 'Púrpura', color: Color(0xFF7B1FA2)),
    AccentPreset(id: 'magenta', nombre: 'Magenta', color: Color(0xFFAD1457)),
    AccentPreset(id: 'fucsia', nombre: 'Fucsia / Rosa', color: Color(0xFFC2185B)),
    AccentPreset(id: 'bronce', nombre: 'Bronce / Café', color: Color(0xFF5D4037)),
    AccentPreset(id: 'grafito', nombre: 'Gris Grafito', color: Color(0xFF37474F)),
  ];

  static Color _contrastePara(Color fondo, {Color oscuro = const Color(0xFF0E1214)}) {
    return ThemeData.estimateBrightnessForColor(fondo) == Brightness.dark
        ? Colors.white
        : oscuro;
  }

  static ThemeData buildTheme({
    required Brightness brightness,
    required Color accentColor,
  }) {
    final isDark = brightness == Brightness.dark;

    // 10% Énfasis ajustado para contraste óptimo según el modo
    final primary = isDark
        ? Color.lerp(accentColor, Colors.white, 0.26)!
        : accentColor;
    final onPrimary = _contrastePara(primary);

    final primaryContainer = isDark
        ? Color.lerp(accentColor, const Color(0xFF14181B), 0.66)!
        : Color.lerp(accentColor, Colors.white, 0.84)!;
    final onPrimaryContainer = isDark
        ? Color.lerp(accentColor, Colors.white, 0.80)!
        : Color.lerp(accentColor, Colors.black, 0.56)!;

    // 60% Fondo base neutro + 30% Superficies de elementos
    final base60 = isDark ? const Color(0xFF0F1215) : const Color(0xFFF4F6F8);
    final elem30Card = isDark ? const Color(0xFF161A1E) : const Color(0xFFFFFFFF);
    final elem30Mid = isDark ? const Color(0xFF1C2126) : const Color(0xFFEBEFF3);
    final elem30High = isDark ? const Color(0xFF232930) : const Color(0xFFE1E6EC);
    final elem30Highest = isDark ? const Color(0xFF2B323B) : const Color(0xFFD7DEE6);
    final border30 = isDark ? const Color(0xFF2D353E) : const Color(0xFFD0D8E0);

    final seeded = ColorScheme.fromSeed(
      seedColor: accentColor,
      brightness: brightness,
    );

    final scheme = seeded.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: primary,
      onSecondary: onPrimary,
      secondaryContainer: primaryContainer,
      onSecondaryContainer: onPrimaryContainer,
      tertiary: primary,
      onTertiary: onPrimary,
      tertiaryContainer: primaryContainer,
      onTertiaryContainer: onPrimaryContainer,
      surface: base60,
      surfaceContainerLowest: isDark ? const Color(0xFF0B0D10) : const Color(0xFFFFFFFF),
      surfaceContainerLow: elem30Card,
      surfaceContainer: elem30Mid,
      surfaceContainerHigh: elem30High,
      surfaceContainerHighest: elem30Highest,
      outlineVariant: border30,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: base60,
      dividerTheme: DividerThemeData(
        color: border30,
        thickness: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: elem30Card,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: base60,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: elem30Card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border30.withValues(alpha: isDark ? 0.85 : 0.75)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: elem30Card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border30),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: elem30Card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: elem30Card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: elem30Mid,
        selectedColor: primaryContainer,
        secondarySelectedColor: primaryContainer,
        checkmarkColor: primary,
        labelStyle: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(
          color: onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
        side: WidgetStateBorderSide.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return BorderSide(
            color: selected ? primary : border30,
            width: selected ? 1.5 : 1.0,
          );
        }),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primary;
            return elem30Card;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return onPrimary;
            return scheme.onSurface;
          }),
          iconColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return onPrimary;
            return scheme.onSurfaceVariant;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return BorderSide(color: primary, width: 1.2);
            }
            return BorderSide(color: border30);
          }),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return onPrimary;
          return scheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return elem30Highest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return border30;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(onPrimary),
        side: BorderSide(color: scheme.onSurfaceVariant, width: 1.5),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return scheme.onSurfaceVariant;
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elem30Card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border30),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border30),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 2),
        ),
        floatingLabelStyle: TextStyle(
          color: primary,
          fontWeight: FontWeight.w600,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: 0.28),
        selectionHandleColor: primary,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        thumbColor: primary,
        inactiveTrackColor: primaryContainer,
      ),
    );
  }
}
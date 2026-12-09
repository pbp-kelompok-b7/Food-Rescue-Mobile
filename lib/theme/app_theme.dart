import 'package:flutter/material.dart';

import 'app_spacing.dart';

abstract final class AppTheme {
  static const _canvas = Color(0xFFF6F7F7);
  static const _border = Color(0xFFDDE3DE);
  static const _muted = Color(0xFF56615A);
  static const organic = Color(0xFFF0F9F1);
  static const harvest = Color(0xFFFFF8EB);
  static const _tapHeight = 48.0;

  static const _colors = ColorScheme.light(
    primary: Color(0xFF2C7A43),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFDCF1DF),
    onPrimaryContainer: Color(0xFF204E2F),
    secondary: Color(0xFF445248),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFE6EBE7),
    onSecondaryContainer: Color(0xFF445248),
    tertiary: Color(0xFFF56636),
    onTertiary: Color(0xFF241B17),
    tertiaryContainer: Color(0xFFFFE5D9),
    onTertiaryContainer: Color(0xFF7B341A),
    surface: Colors.white,
    onSurface: Color(0xFF1E251F),
    onSurfaceVariant: _muted,
    surfaceContainerHighest: Color(0xFFEEF1EF),
    outline: Color(0xFF738077),
    outlineVariant: _border,
    error: Color(0xFFC0392B),
    onError: Colors.white,
    errorContainer: Color(0xFFFBE9E7),
    onErrorContainer: Color(0xFF922B21),
  );

  static const _controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
  );
  static const _buttonText = TextStyle(
    fontFamily: 'Nunito',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation.weight(600)],
  );
  static const _brandHeading = TextStyle(
    fontFamily: 'Unbounded',
    color: Color(0xFF1E251F),
    fontSize: 24,
    height: 1.3,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation.weight(600)],
  );
  static const caption = TextStyle(
    fontFamily: 'Silkscreen',
    fontSize: 12,
    height: 1.33,
  );

  static final ThemeData light = _buildLightTheme();

  static ThemeData _buildLightTheme() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: _colors,
      fontFamily: 'Nunito',
      scaffoldBackgroundColor: _canvas,
    );
    final text = base.textTheme;
    final textTheme = text.copyWith(
      headlineLarge: _brandHeading.copyWith(fontSize: 28),
      headlineMedium: _brandHeading,
      headlineSmall: _brandHeading.copyWith(fontSize: 20),
      titleLarge: text.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        fontVariations: const [FontVariation.weight(700)],
      ),
      bodyLarge: text.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
        letterSpacing: 0,
      ),
      bodyMedium: text.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.5,
        letterSpacing: 0,
      ),
      labelLarge: text.labelLarge?.merge(_buttonText),
      labelSmall: text.labelSmall?.copyWith(
        fontSize: 12,
        height: 1.33,
        fontWeight: FontWeight.w600,
        fontVariations: const [FontVariation.weight(600)],
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarThemeData(
        backgroundColor: _colors.surface,
        foregroundColor: _colors.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: _colors.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _colors.surface,
        indicatorColor: _colors.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            color: selected ? _colors.onPrimaryContainer : _muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? _colors.onPrimaryContainer : _muted,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _colors.primary,
          foregroundColor: _colors.onPrimary,
          textStyle: _buttonText,
          minimumSize: const Size(_tapHeight, _tapHeight),
          shape: _controlShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _colors.onPrimaryContainer,
          overlayColor: _colors.primary,
          textStyle: _buttonText,
          minimumSize: const Size(_tapHeight, _tapHeight),
          shape: _controlShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: _colors.onPrimaryContainer,
          textStyle: _buttonText,
          minimumSize: const Size(_tapHeight, _tapHeight),
          shape: _controlShape,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: _colors.surface,
        constraints: const BoxConstraints(minHeight: _tapHeight),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.medium,
          vertical: AppSpacing.medium,
        ),
        border: _inputBorder(_colors.outline),
        enabledBorder: _inputBorder(_colors.outline),
        disabledBorder: _inputBorder(_border),
        focusedBorder: _inputBorder(_colors.primary, width: 2),
        errorBorder: _inputBorder(_colors.error),
        focusedErrorBorder: _inputBorder(_colors.error, width: 2),
        floatingLabelStyle: TextStyle(color: _colors.onPrimaryContainer),
        hintStyle: const TextStyle(color: _muted),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(_colors.surface),
          shape: const WidgetStatePropertyAll(_controlShape),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
      ),
      dialogTheme: const DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.dialog)),
        ),
      ),
      dividerTheme: const DividerThemeData(color: _border),
      focusColor: organic,
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.control)),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}

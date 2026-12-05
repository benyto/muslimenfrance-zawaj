import 'package:flutter/material.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.raised,
    required this.muted,
    required this.soft,
    required this.accentInk,
    required this.border,
  });
  final Color raised;
  final Color muted;
  final Color soft;
  final Color accentInk;
  final Color border;
  @override
  AppColors copyWith({
    Color? raised,
    Color? muted,
    Color? soft,
    Color? accentInk,
    Color? border,
  }) => AppColors(
    raised: raised ?? this.raised,
    muted: muted ?? this.muted,
    soft: soft ?? this.soft,
    accentInk: accentInk ?? this.accentInk,
    border: border ?? this.border,
  );
  @override
  AppColors lerp(covariant AppColors? other, double t) => other == null
      ? this
      : AppColors(
          raised: Color.lerp(raised, other.raised, t)!,
          muted: Color.lerp(muted, other.muted, t)!,
          soft: Color.lerp(soft, other.soft, t)!,
          accentInk: Color.lerp(accentInk, other.accentInk, t)!,
          border: Color.lerp(border, other.border, t)!,
        );
}

abstract final class AppTheme {
  static ThemeData get light => _build(false);
  static ThemeData get dark => _build(true);

  static ThemeData _build(bool dark) {
    final surface = Color(dark ? 0xff0b1f28 : 0xfffaf7f2);
    final ink = Color(dark ? 0xfff3efe9 : 0xff1c1917);
    final primary = Color(dark ? 0xff5fa9c6 : 0xff10465a);
    final onPrimary = Color(dark ? 0xff06171e : 0xfffaf7f2);
    final colors = AppColors(
      raised: Color(dark ? 0xff102a35 : 0xffffffff),
      muted: Color(dark ? 0xff9aaab2 : 0xff6b625c),
      soft: Color(dark ? 0xff14323f : 0xffe3edf1),
      accentInk: Color(dark ? 0xffd9a441 : 0xff9a6419),
      border: Color(dark ? 0xff587b88 : 0xff998566),
    );
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          surface: surface,
          onSurface: ink,
          secondary: colors.accentInk,
          error: Color(dark ? 0xfff2938c : 0xffb3261e),
          outline: colors.border,
        );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return base.copyWith(
      scaffoldBackgroundColor: surface,
      extensions: [colors],
      textTheme: base.textTheme
          .apply(bodyColor: ink, displayColor: ink)
          .copyWith(
            headlineLarge: base.textTheme.headlineLarge?.copyWith(
              fontFamily: 'serif',
              fontSize: 38,
              height: 1.15,
              color: ink,
            ),
            headlineMedium: base.textTheme.headlineMedium?.copyWith(
              fontFamily: 'serif',
              fontSize: 30,
              color: ink,
            ),
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: colors.raised,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.raised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: shape,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        showDragHandle: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.raised,
        indicatorColor: colors.soft,
      ),
      dividerTheme: DividerThemeData(
        color: colors.border.withValues(alpha: .3),
      ),
    );
  }
}

extension ThemeContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}

import 'package:badgemagic/theme/color.dart';
import 'package:material_ui/material_ui.dart';

/// The colors that differ between the light and the dark theme.
///
/// Read them with `context.colors`. Colors that are the same in both themes,
/// such as [colorPrimary], are constants in `color.dart`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// Behind everything else on a screen.
  final Color ground;

  /// Cards, sheets, dialogs and input fields.
  final Color surface;

  /// Quiet fills: tracks, secondary buttons and unselected chips.
  final Color muted;

  final Color onSurface;
  final Color textMuted;
  final Color border;
  final Color disabled;

  /// Red that is readable as text or an icon on [surface].
  final Color accent;

  /// The fill and content of selected chips and segments.
  final Color selected;
  final Color onSelected;

  const AppColors({
    required this.ground,
    required this.surface,
    required this.muted,
    required this.onSurface,
    required this.textMuted,
    required this.border,
    required this.disabled,
    required this.accent,
    required this.selected,
    required this.onSelected,
  });

  static const light = AppColors(
    ground: Color(0xFFF4F4F6),
    surface: Color(0xFFFFFFFF),
    muted: Color(0xFFE6E6EA),
    onSurface: Color(0xFF1B1B1F),
    textMuted: Color(0xFF5C5C66),
    border: Color(0xFFD9D9DF),
    disabled: Color(0xFF9E9EA6),
    accent: Color(0xFFC62828),
    selected: Color(0xFF1B1B1F),
    onSelected: Color(0xFFFFFFFF),
  );

  static const dark = AppColors(
    ground: Color(0xFF121215),
    surface: Color(0xFF1E1E23),
    muted: Color(0xFF2D2D34),
    onSurface: Color(0xFFECECF1),
    textMuted: Color(0xFFA9A9B4),
    border: Color(0xFF3B3B44),
    disabled: Color(0xFF6C6C77),
    accent: Color(0xFFFF8A80),
    selected: Color(0xFFECECF1),
    onSelected: Color(0xFF1B1B1F),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      ground: mix(ground, other.ground),
      surface: mix(surface, other.surface),
      muted: mix(muted, other.muted),
      onSurface: mix(onSurface, other.onSurface),
      textMuted: mix(textMuted, other.textMuted),
      border: mix(border, other.border),
      disabled: mix(disabled, other.disabled),
      accent: mix(accent, other.accent),
      selected: mix(selected, other.selected),
      onSelected: mix(onSelected, other.onSelected),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

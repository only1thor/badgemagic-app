import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/theme/color.dart';
import 'package:material_ui/material_ui.dart';

/// A setting that is either on or off.
class SwitchSetting extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchSetting({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      secondary: icon == null
          ? null
          : Icon(icon,
              color: value ? context.colors.accent : context.colors.textMuted),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      activeTrackColor: colorPrimary,
      value: value,
      onChanged: onChanged,
    );
  }
}

/// Settings that belong together, on one card below a title.
class SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const SettingsGroup({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Semantics(
              header: true,
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

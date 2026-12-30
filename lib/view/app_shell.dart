import 'package:badgemagic/l10n/l10n_context.dart';
import 'package:badgemagic/theme/app_colors.dart';
import 'package:badgemagic/view/home_screen.dart';
import 'package:badgemagic/view/saved_screen.dart';
import 'package:badgemagic/view/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

enum _Page { create, saved, settings }

/// The main navigation: a bar at the bottom of small windows, a rail beside
/// large ones. Large windows show the saved badges next to the editor.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const double _wideWidth = 840;

  /// Keeps phones that are held sideways out of the wide layout.
  static const double _wideMinHeight = 500;
  static const double _savedPanelWidth = 372;

  // Keep the screens alive when a resize moves them to the other layout.
  final _editorKey = GlobalKey();
  final _savedKey = GlobalKey();
  final _settingsKey = GlobalKey();

  _Page _page = _Page.create;
  bool _settingsOpened = false;

  void _open(_Page page) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _page = page;
      if (page == _Page.settings) _settingsOpened = true;
    });
  }

  Widget _settings() => _settingsOpened
      ? SettingsScreen(key: _settingsKey)
      : const SizedBox.shrink();

  Widget _saved() =>
      SavedScreen(key: _savedKey, onOpened: () => _open(_Page.create));

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _page == _Page.create,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(_Page.create);
      },
      // The constraints, unlike the window size, are never out of date while
      // the screen turns.
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= _wideWidth &&
                constraints.maxHeight >= _wideMinHeight
            ? _buildWide()
            : _buildNarrow(),
      ),
    );
  }

  Widget _buildNarrow() {
    final l10n = context.l10n;
    return Scaffold(
      body: IndexedStack(
        index: _page.index,
        children: [
          HomeScreen(key: _editorKey, onSeeAllSaved: () => _open(_Page.saved)),
          _saved(),
          _settings(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _page.index,
        onDestinationSelected: (index) => _open(_Page.values[index]),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.edit_outlined), label: l10n.create),
          NavigationDestination(
              icon: const Icon(Icons.collections_bookmark_outlined),
              label: l10n.saved),
          NavigationDestination(
              icon: const Icon(Icons.settings_outlined), label: l10n.settings),
        ],
      ),
    );
  }

  Widget _buildWide() {
    final l10n = context.l10n;
    final showsSettings = _page == _Page.settings;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            labelType: NavigationRailLabelType.all,
            selectedIndex: showsSettings ? 1 : 0,
            onDestinationSelected: (index) =>
                _open(index == 0 ? _Page.create : _Page.settings),
            destinations: [
              NavigationRailDestination(
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(l10n.create)),
              NavigationRailDestination(
                  icon: const Icon(Icons.settings_outlined),
                  label: Text(l10n.settings)),
            ],
          ),
          VerticalDivider(width: 1, color: context.colors.border),
          Expanded(
            child: IndexedStack(
              index: showsSettings ? 1 : 0,
              children: [
                Row(
                  children: [
                    Expanded(
                        child:
                            HomeScreen(key: _editorKey, hasSavedPanel: true)),
                    VerticalDivider(width: 1, color: context.colors.border),
                    SizedBox(width: _savedPanelWidth, child: _saved()),
                  ],
                ),
                _settings(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

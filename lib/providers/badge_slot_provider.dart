import 'package:material_ui/material_ui.dart';

class BadgeSlotProvider with ChangeNotifier {
  final Set<String> _selectedBadges = {};
  static const int maxSelectedBadges = 8;

  bool _isSelecting = false;
  bool get isSelecting => _isSelecting;

  void startSelecting() {
    _isSelecting = true;
    notifyListeners();
  }

  Set<String> get selectedBadges => _selectedBadges;

  bool isSelected(String badgeKey) => _selectedBadges.contains(badgeKey);

  bool get canSelectMore => _selectedBadges.length < maxSelectedBadges;

  void toggleSelection(String badgeKey) {
    if (_selectedBadges.contains(badgeKey)) {
      _selectedBadges.remove(badgeKey);
      notifyListeners();
    } else if (_selectedBadges.length < maxSelectedBadges) {
      _selectedBadges.add(badgeKey);
      notifyListeners();
    }
  }

  /// Ends selecting and forgets which badges were selected.
  void clearSelections() {
    if (!_isSelecting && _selectedBadges.isEmpty) return;
    _isSelecting = false;
    _selectedBadges.clear();
    notifyListeners();
  }
}

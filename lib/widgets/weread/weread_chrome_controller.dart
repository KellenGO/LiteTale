import 'package:flutter/foundation.dart';

enum WeReadBottomPanel { none, progress, theme, font }

/// Remembers the reader's position before a progress scrub or chapter jump so
/// WeRead's "返回上一位置" pill can restore it with a single tap.
@immutable
class WeReadJumpAnchor {
  const WeReadJumpAnchor({
    required this.aid,
    required this.cid,
    required this.chapterTitle,
    this.pageIndex,
    this.textOffset,
  });

  final String aid;
  final String cid;
  final String chapterTitle;
  final int? pageIndex;
  final int? textOffset;
}

class WeReadChromeController extends ChangeNotifier {
  WeReadBottomPanel _activePanel = WeReadBottomPanel.none;
  WeReadJumpAnchor? _jumpAnchor;

  WeReadBottomPanel get activePanel => _activePanel;
  WeReadJumpAnchor? get jumpAnchor => _jumpAnchor;

  void togglePanel(WeReadBottomPanel panel) {
    final next = _activePanel == panel ? WeReadBottomPanel.none : panel;
    if (next == _activePanel) return;
    _activePanel = next;
    notifyListeners();
  }

  void setPanel(WeReadBottomPanel panel) {
    if (_activePanel == panel) return;
    _activePanel = panel;
    notifyListeners();
  }

  void collapsePanel() {
    if (_activePanel == WeReadBottomPanel.none) return;
    _activePanel = WeReadBottomPanel.none;
    notifyListeners();
  }

  void pushJumpAnchor(WeReadJumpAnchor anchor) {
    _jumpAnchor = anchor;
    notifyListeners();
  }

  WeReadJumpAnchor? consumeJumpAnchor() {
    final current = _jumpAnchor;
    if (current == null) return null;
    _jumpAnchor = null;
    notifyListeners();
    return current;
  }

  void clearJumpAnchor() {
    if (_jumpAnchor == null) return;
    _jumpAnchor = null;
    notifyListeners();
  }
}

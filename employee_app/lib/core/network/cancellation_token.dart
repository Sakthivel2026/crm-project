typedef CancellationListener = void Function(String? reason);

/// Lightweight, transport-agnostic cancellation signal used across domain and
/// presentation layers to abort superseded HTTP requests cleanly.
class CancellationToken {
  bool _isCancelled = false;
  String? _reason;
  final List<CancellationListener> _listeners = [];

  bool get isCancelled => _isCancelled;
  String? get reason => _reason;

  void cancel([String? reason]) {
    if (_isCancelled) {
      return;
    }
    _isCancelled = true;
    _reason = reason;
    final snapshot = List<CancellationListener>.of(_listeners);
    _listeners.clear();
    for (final listener in snapshot) {
      listener(reason);
    }
  }

  void addListener(CancellationListener listener) {
    if (_isCancelled) {
      listener(_reason);
      return;
    }
    _listeners.add(listener);
  }

  void removeListener(CancellationListener listener) {
    _listeners.remove(listener);
  }
}

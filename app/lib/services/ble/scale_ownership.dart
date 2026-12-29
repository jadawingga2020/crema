import 'package:flutter/foundation.dart';

/// Identifies which CREMA mode currently owns the shared Bluetooth scale session.
///
/// Only one active workflow may consume and drive scale readings at a time:
/// either [espressoShot] (Shot Analyzer) or [recipeScale] (Recipe Scale Mode).
enum ScaleOwner {
  none,
  espressoShot,
  recipeScale,
}

/// Coordinates exclusive scale-session ownership between Espresso Shot Analyzer
/// and Recipe Scale Mode without duplicating Bluetooth connections.
class ScaleOwnershipCoordinator extends ChangeNotifier {
  ScaleOwner _owner = ScaleOwner.none;

  ScaleOwner get owner => _owner;
  bool get isIdle => _owner == ScaleOwner.none;
  bool get isOwnedByEspresso => _owner == ScaleOwner.espressoShot;
  bool get isOwnedByRecipeScale => _owner == ScaleOwner.recipeScale;

  /// Attempts to acquire exclusive scale ownership for [requester].
  ///
  /// Returns `true` when ownership is granted (or already held by [requester]).
  /// Returns `false` if the other mode currently holds an active session.
  bool tryAcquire(ScaleOwner requester) {
    if (requester == ScaleOwner.none) return true;
    if (_owner == ScaleOwner.none || _owner == requester) {
      if (_owner != requester) {
        _owner = requester;
        notifyListeners();
      }
      return true;
    }
    return false;
  }

  /// Releases ownership if and only if [requester] currently holds it.
  void release(ScaleOwner requester) {
    if (_owner != requester) return;
    _owner = ScaleOwner.none;
    notifyListeners();
  }

  /// Checks whether [requester] is allowed to start a new session right now.
  bool canAcquire(ScaleOwner requester) =>
      _owner == ScaleOwner.none || _owner == requester;
}

import 'dart:async';

import 'package:flutter/foundation.dart';

/// go_router re-runs its redirect when a Listenable notifies. Cubits expose
/// a Stream, so this adapts one to the other.
class StreamListenable extends ChangeNotifier {
  StreamListenable(Stream<dynamic> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

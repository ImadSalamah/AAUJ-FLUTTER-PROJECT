import 'package:flutter/foundation.dart';

/// Notifies listeners whenever the server rejects the saved token.
final ValueNotifier<int> tokenForbiddenNotifier = ValueNotifier<int>(0);

/// Call this when a 403 response is detected to trigger a logout flow.
void notifyTokenForbidden() {
  tokenForbiddenNotifier.value++;
}

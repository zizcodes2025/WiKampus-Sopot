import 'package:flutter/widgets.dart';

import 'auth_session.dart';

/// Makes the [AuthSession] available to every screen.
class AuthScope extends InheritedNotifier<AuthSession> {
  const AuthScope({
    super.key,
    required AuthSession session,
    required super.child,
  }) : super(notifier: session);

  /// Returns the session and rebuilds the caller when it changes.
  static AuthSession of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'No AuthScope found above this widget.');
    return scope!.notifier!;
  }

  /// Returns the session without subscribing to changes. Use in callbacks.
  static AuthSession read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'No AuthScope found above this widget.');
    return scope!.notifier!;
  }
}

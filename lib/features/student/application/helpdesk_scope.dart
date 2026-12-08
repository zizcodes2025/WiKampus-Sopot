import 'package:flutter/widgets.dart';

import '../data/helpdesk_repository.dart';

/// Makes the [HelpdeskRepository] available to the requester screens.
class HelpdeskScope extends InheritedWidget {
  const HelpdeskScope({
    super.key,
    required this.repository,
    required super.child,
  });

  final HelpdeskRepository repository;

  static HelpdeskRepository of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<HelpdeskScope>();
    assert(scope != null, 'No HelpdeskScope found above this widget.');
    return scope!.repository;
  }

  @override
  bool updateShouldNotify(HelpdeskScope oldWidget) =>
      repository != oldWidget.repository;
}

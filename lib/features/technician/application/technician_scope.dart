import 'package:flutter/widgets.dart';

import '../data/technician_repository.dart';

/// Makes the [TechnicianRepository] available to the technician screens.
class TechnicianScope extends InheritedWidget {
  const TechnicianScope({
    super.key,
    required this.repository,
    required super.child,
  });

  final TechnicianRepository repository;

  static TechnicianRepository of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<TechnicianScope>();
    assert(scope != null, 'No TechnicianScope found above this widget.');
    return scope!.repository;
  }

  @override
  bool updateShouldNotify(TechnicianScope oldWidget) =>
      repository != oldWidget.repository;
}

import 'package:flutter/material.dart';

/// Records widget and app lifecycle events of a screen.
/// Use as: `with WidgetsBindingObserver, LifecycleObserverMixin<MyScreen>`.
mixin LifecycleObserverMixin<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  /// Newest entry last. Shared by all screens so it can be shown inside the app.
  static final List<String> entries = [];

  String get screenName;

  /// Override to react when the app returns to the foreground.
  void onAppResumed() {}

  void logLifecycle(String event) {
    final time = TimeOfDay.now();
    final stamp = '${time.hour}:${time.minute.toString().padLeft(2, '0')}';
    entries.add('$stamp  $screenName: $event');
    if (entries.length > 60) entries.removeAt(0);
    debugPrint('[lifecycle] $screenName: $event');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    logLifecycle('initState');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    logLifecycle('didChangeDependencies');
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    logLifecycle('didUpdateWidget');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    logLifecycle('app ${state.name}');
    if (state == AppLifecycleState.resumed) onAppResumed();
  }

  @override
  void deactivate() {
    logLifecycle('deactivate');
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    logLifecycle('dispose');
    super.dispose();
  }
}

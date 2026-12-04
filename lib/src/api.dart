import 'dart:async';

import 'client.dart';
import 'scope.dart';

/// Global singleton API, mirroring the Python/JS SDKs.
class Bugwatch {
  static BugwatchClient? _client;

  static bool get isInitialized => _client != null;

  /// Initialize the SDK. HTTPS enforced (allowHttp is dev-only).
  static void init(
    String dsn, {
    String environment = 'production',
    String? release,
    bool debug = false,
    bool sendDefaultPii = false,
    bool allowHttp = false,
  }) {
    _client = BugwatchClient(
      dsn: dsn,
      environment: environment,
      release: release,
      debug: debug,
      sendDefaultPii: sendDefaultPii,
      allowHttp: allowHttp,
    );
  }

  static BugwatchClient get _c =>
      _client ?? (throw StateError('Bugwatch.init must be called before use'));

  static BugwatchScope get scope => _c.scope;

  static void setUser(Map<String, dynamic>? user) => _c.scope.setUser(user);
  static void setTag(String key, String value) => _c.scope.setTag(key, value);
  static void setContext(Map<String, dynamic> context) =>
      _c.scope.setContext(context);
  static void addBreadcrumb(String message,
          {String? category, String level = 'info', Map<String, dynamic>? data}) =>
      _c.scope.addBreadcrumb(message,
          category: category, level: level, data: data);

  /// Capture a Flutter/Dart exception. Safe to call from runZonedGuarded.
  static String? captureException(Object error, StackTrace? stackTrace,
      {String level = 'error', Map<String, String>? tags}) {
    final eventId = DateTime.now().microsecondsSinceEpoch.toRadixString(16).padLeft(32, '0');
    _c.send(_c.buildPayload(
      eventId: eventId,
      level: level,
      message: '${error.runtimeType}: $error',
      culprit: culpritFrom(stackTrace),
      exception: exceptionPayload(error, stackTrace),
      tags: tags,
    ));
    return eventId;
  }

  static String? captureMessage(String message,
      {String level = 'info', Map<String, String>? tags}) {
    final eventId = DateTime.now().microsecondsSinceEpoch.toRadixString(16).padLeft(32, '0');
    _c.send(_c.buildPayload(
      eventId: eventId,
      level: level,
      message: message,
      culprit: null,
      tags: tags,
    ));
    return eventId;
  }

  static Future<bool> flush([Duration timeout = const Duration(seconds: 5)]) =>
      _c.flush(timeout);
}

/// Flutter helper: wrap runApp to auto-capture uncaught zone errors.
///
/// ```dart
/// void main() {
///   Bugwatch.init('https://bw-KEY@bugwatch-api.querymindx.tech/api/22');
///   runZonedGuarded(() => runApp(MyApp()), Bugwatch.captureException);
/// }
/// ```

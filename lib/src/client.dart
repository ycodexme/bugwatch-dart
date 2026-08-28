import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import 'dsn.dart';
import 'scope.dart';

class BugwatchClient {
  final BugwatchDsn dsn;
  final String environment;
  final String? release;
  final bool debug;
  final bool sendDefaultPii;
  final BugwatchScope scope = BugwatchScope();

  final List<Future<void>> _inFlight = [];
  static const _maxInFlight = 50;

  BugwatchClient({
    required String dsn,
    required this.environment,
    this.release,
    this.debug = false,
    this.sendDefaultPii = false,
    bool allowHttp = false,
  }) : dsn = BugwatchDsn.parse(dsn, allowHttp: allowHttp);

  Map<String, dynamic> buildPayload({
    required String eventId,
    required String level,
    required String message,
    String? culprit,
    Map<String, dynamic>? exception,
    Map<String, dynamic>? user,
    Map<String, String>? tags,
  }) {
    final snap = scope.snapshot();
    final payload = <String, dynamic>{
      'event_id': eventId,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'level': level,
      'message': message,
      'culprit': culprit,
      'environment': environment,
      'release': release,
      'platform': 'dart',
    };
    if (exception != null) payload['exception'] = exception;
    final mergedUser = user ?? snap['user'] as Map<String, dynamic>?;
    if (mergedUser != null) {
      final cleanUser = stripPiiUser(mergedUser);
      if (cleanUser != null) payload['user'] = cleanUser;
    }
    final mergedTags = <String, String>{...(snap['tags'] as Map), ...?tags};
    if (mergedTags.isNotEmpty) payload['tags'] = mergedTags;
    final crumbs = snap['breadcrumbs'] as List;
    if (crumbs.isNotEmpty) payload['breadcrumbs'] = crumbs;
    final req = (snap['context'] as Map)['request'];
    if (req != null) {
      payload['request'] =
          sendDefaultPii ? req : stripPiiRequest(Map<String, dynamic>.from(req));
    }
    return payload;
  }

  Future<void> send(Map<String, dynamic> payload) async {
    final future = _post(payload);
    _inFlight.add(future);
    future.whenComplete(() => _inFlight.remove(future));
    while (_inFlight.length > _maxInFlight) {
      await Future.any(_inFlight.toList());
    }
  }

  Future<bool> flush([Duration timeout = const Duration(seconds: 5)]) async {
    if (_inFlight.isEmpty) return true;
    final deadline = DateTime.now().add(timeout);
    for (final f in List<Future<void>>.from(_inFlight)) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) return false;
      try {
        await f.timeout(remaining);
      } catch (_) {}
    }
    return true;
  }

  Future<void> _post(Map<String, dynamic> payload) async {
    try {
      final uri = Uri.parse(dsn.storeUrl);
      final request = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..headers['X-Bugwatch-Key'] = dsn.publicKey
        ..headers['User-Agent'] = 'Bugwatch-Dart/0.1.0'
        ..body = jsonEncode(payload);
      final response =
          await request.send().timeout(const Duration(seconds: 5));
      await response.stream.drain<void>();
    } catch (e) {
      if (debug) {
        // ignore: avoid_print
        print('bugwatch: send failed: $e');
      }
    }
  }
}

/// Extracts exception info from a Dart/Flutter error + stack trace.
Map<String, dynamic>? exceptionPayload(Object error, StackTrace? stackTrace) {
  final frames = (stackTrace?.toString() ?? '')
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .take(50)
      .map((line) {
    final l = line.trim();
    final match = RegExp(r'^#?\d*\s*(.+?)\s+\((.+?):(\d+)(?::\d+)?\)$').firstMatch(l);
    if (match != null) {
      return <String, dynamic>{
        'function': match.group(1),
        'filename': match.group(2),
        'lineno': int.tryParse(match.group(3) ?? '0') ?? 0,
      };
    }
    return <String, dynamic>{'filename': l};
  }).toList();
  return {
    'type': error.runtimeType.toString(),
    'value': error.toString(),
    'stacktrace': {'frames': frames},
  };
}

String? culpritFrom(StackTrace? stackTrace) {
  if (stackTrace == null) return null;
  final first =
      stackTrace.toString().split('\n').where((l) => l.trim().isNotEmpty).firstOrNull;
  if (first == null) return null;
  final match = RegExp(r'\((.+?):(\d+)').firstMatch(first.trim());
  if (match == null) return null;
  final file = match.group(1)!.split('/').last;
  return '$file:${match.group(2)}';
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

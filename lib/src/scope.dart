const _piiKeys = {'email', 'username', 'ip_address', 'ip'};
const _sensitiveHeaders = {
  'cookie',
  'authorization',
  'x-bugwatch-key',
  'set-cookie',
};

Map<String, dynamic>? stripPiiUser(Map<String, dynamic>? user) {
  if (user == null) return null;
  return Map.fromEntries(user.entries
      .where((e) => !_piiKeys.contains(e.key.toLowerCase()))
      .map((e) => MapEntry(e.key, e.value)));
}

Map<String, dynamic> stripPiiRequest(Map<String, dynamic> req) {
  final out = Map<String, dynamic>.from(req);
  final headers = out['headers'];
  if (headers is Map) {
    out['headers'] = Map.fromEntries(headers.entries
        .where((e) => !_sensitiveHeaders.contains(e.key.toString().toLowerCase()))
        .map((e) => MapEntry(e.key.toString(), e.value)));
  }
  return out;
}

/// Global scope: tags, user, breadcrumbs, context. Thread-safe enough for
/// single-isolate Dart; Flutter web/server use the same single isolate.
class BugwatchScope {
  final Map<String, String> _tags = {};
  Map<String, dynamic>? _user;
  final List<Map<String, dynamic>> _breadcrumbs = [];
  final Map<String, dynamic> _context = {};
  static const int _maxBreadcrumbs = 100;

  void setUser(Map<String, dynamic>? user) {
    _user = user == null ? null : stripPiiUser(user);
  }

  void setTag(String key, String value) {
    _tags[key] = value;
  }

  void setContext(Map<String, dynamic> context) {
    _context.addAll(context);
  }

  void addBreadcrumb(String message,
      {String? category, String level = 'info', Map<String, dynamic>? data}) {
    final crumb = <String, dynamic>{
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'message': message,
      'level': level,
      if (category != null) 'category': category,
      if (data != null) 'data': data,
    };
    _breadcrumbs.add(crumb);
    if (_breadcrumbs.length > _maxBreadcrumbs) _breadcrumbs.removeAt(0);
  }

  void clearRequest() {
    _context.remove('request');
  }

  Map<String, dynamic> snapshot() {
    final user = _user;
    return {
      'tags': Map<String, String>.from(_tags),
      'user': user == null ? null : Map<String, dynamic>.from(user),
      'breadcrumbs':
          _breadcrumbs.map((b) => Map<String, dynamic>.from(b)).toList(),
      'context': Map<String, dynamic>.from(_context),
    };
  }
}

/// DSN parsing: https://<public_key>@<host>/api/<project_id>
class BugwatchDsn {
  final String publicKey;
  final String baseUrl;
  final String projectId;
  final String storeUrl;

  const BugwatchDsn({
    required this.publicKey,
    required this.baseUrl,
    required this.projectId,
    required this.storeUrl,
  });

  static BugwatchDsn parse(String dsn, {bool allowHttp = false}) {
    final raw = dsn.trim();
    if (raw.isEmpty) {
      throw ArgumentError('DSN must be a non-empty string');
    }
    final uri = Uri.tryParse(raw);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError(
          'Invalid DSN scheme: expected https (got: ${uri?.scheme})');
    }
    if (uri.scheme == 'http' && !allowHttp) {
      throw ArgumentError(
          'HTTP DSN refused. Use https:// (allowHttp is dev-only)');
    }
    final userInfo = uri.userInfo;
    if (userInfo.isEmpty) {
      throw ArgumentError("DSN missing public key before '@'");
    }
    if (uri.host.isEmpty) {
      throw ArgumentError('DSN missing host');
    }
    final segments = uri.path.split('/').where((s) => s.isNotEmpty).toList();
    String projectId;
    if (segments.length >= 2 && segments[0].toLowerCase() == 'api') {
      projectId = segments[1];
    } else if (segments.isNotEmpty) {
      projectId = segments[0];
    } else {
      throw ArgumentError('DSN missing project_id in path');
    }
    final port = uri.hasPort ? ':${uri.port}' : '';
    final base = '${uri.scheme}://${uri.host}$port';
    return BugwatchDsn(
      publicKey: userInfo,
      baseUrl: base,
      projectId: projectId,
      storeUrl: '$base/api/$projectId/store/',
    );
  }
}

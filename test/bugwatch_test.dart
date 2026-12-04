import 'package:test/test.dart';
import 'package:bugwatch_sdk/bugwatch_sdk.dart';

void main() {
  group('DSN', () {
    test('parses valid DSN', () {
      final d = BugwatchDsn.parse('https://bw-abc123@bugwatch-api.querymindx.tech/api/22');
      expect(d.publicKey, 'bw-abc123');
      expect(d.baseUrl, 'https://bugwatch-api.querymindx.tech');
      expect(d.projectId, '22');
      expect(d.storeUrl, 'https://bugwatch-api.querymindx.tech/api/22/store/');
    });
    test('rejects http by default', () {
      expect(() => BugwatchDsn.parse('http://k@h/api/1'), throwsArgumentError);
    });
    test('allows http opt-in', () {
      final d = BugwatchDsn.parse('http://k@localhost:8011/api/1', allowHttp: true);
      expect(d.baseUrl, 'http://localhost:8011');
    });
    test('rejects missing key', () {
      expect(() => BugwatchDsn.parse('https://h/api/1'), throwsArgumentError);
    });
    test('rejects missing project', () {
      expect(() => BugwatchDsn.parse('https://k@h'), throwsArgumentError);
    });
  });

  group('PII', () {
    test('strips pii from user', () {
      final clean = stripPiiUser({'id': 1, 'email': 'a@b.c', 'name': 'Bob', 'ip_address': '1.2.3.4'});
      expect(clean, {'id': 1, 'name': 'Bob'});
    });
    test('strips sensitive headers', () {
      final clean = stripPiiRequest({
        'method': 'GET',
        'headers': {'Cookie': 'x', 'Authorization': 'Bearer t', 'Accept': '*/*'},
      });
      expect(clean['headers'], {'Accept': '*/*'});
      expect(clean['method'], 'GET');
    });
  });

  group('Payload', () {
    late BugwatchClient client;
    setUp(() {
      client = BugwatchClient(dsn: 'https://k@testhost/api/9', environment: 'test', release: '1.2.3');
    });
    test('payload shape', () {
      client.scope.setTag('env', 'ci');
      client.scope.setUser({'id': 7, 'email': 'x@y.z'});
      client.scope.addBreadcrumb('clicked', category: 'ui');
      final p = client.buildPayload(
        eventId: 'e' * 32,
        level: 'error',
        message: 'boom',
        culprit: 'app.dart:10',
        exception: {'type': 'StateError', 'value': 'boom', 'stacktrace': {'frames': []}},
      );
      expect(p['event_id'], 'e' * 32);
      expect(p['level'], 'error');
      expect(p['environment'], 'test');
      expect(p['release'], '1.2.3');
      expect(p['platform'], 'dart');
      expect((p['exception'] as Map)['type'], 'StateError');
      expect(p['tags'], {'env': 'ci'});
      expect(p['user'], {'id': 7}); // email stripped
      expect((p['breadcrumbs'] as List).length, 1);
    });
    test('exception payload from real error', () {
      try {
        throw StateError('bad input');
      } catch (e, st) {
        final payload = exceptionPayload(e, st);
        expect(payload!['type'], 'StateError');
        expect(payload['value'], contains('bad input'));
        expect((payload['stacktrace'] as Map)['frames'], isA<List>());
      }
    });
    test('init guard', () {
      expect(() => Bugwatch.scope, throwsStateError);
    });
  });
}

import 'package:bugwatch_sdk/bugwatch_sdk.dart';

Future<void> main() async {
  Bugwatch.init(
    'https://fc52164cd6faf5f7244edf4b7f6ac910@bugwatch-api.querymindx.tech/api/1',
    environment: 'production',
    release: '1.0.0',
  );
  try {
    throw StateError('Dart SDK live test');
  } catch (e, st) {
    final id1 = Bugwatch.captureException(e, st);
    // ignore: avoid_print
    print('sent: $id1');
  }
  final id2 = Bugwatch.captureMessage('Dart SDK live message', level: 'info');
  // ignore: avoid_print
  print('sent: $id2');
  await Bugwatch.flush();
}

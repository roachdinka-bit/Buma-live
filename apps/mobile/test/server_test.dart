import 'package:buma_live/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Only accept bare HTTPS origins and debug-only private IPv4', () {
    expect(
      serverOrigin(' https://api.example.test/ '),
      'https://api.example.test',
    );
    for (final bad in [
      'http://example.test',
      'https://user:pass@host',
      'https://host?key',
      'https://host/path',
      'http://172.32.0.1',
      'http://10.999.0.1',
      'http://010.0.0.1',
      '',
    ]) {
      expect(serverOrigin(bad), isNull, reason: bad);
    }
    for (final local in [
      'http://10.0.2.2:4000',
      'http://192.168.1.2:4000',
      'http://172.31.1.1',
    ]) {
      expect(serverOrigin(local), local);
      expect(serverOrigin(local, debug: false), isNull);
    }
  });
  testWidgets('Unconfigured pilot offers setup and a separate demo', (
    tester,
  ) async {
    await tester.pumpWidget(BumaApp(api: Api()..baseUrl = ''));
    await tester.pumpAndSettle();
    expect(find.text('Сервер холбох'), findsOneWidget);
    await tester.tap(find.text('Загварын үзүүлэн'));
    await tester.pumpAndSettle();
    expect(find.text('ЗАГВАРЫН ҮЗҮҮЛЭН'), findsOneWidget);
  });
}

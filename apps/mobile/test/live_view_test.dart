import 'package:buma_live/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class StreamApi extends Api {
  int attempts = 0;

  @override
  Future<dynamic> request(String path, {Data? body}) async {
    expect(path, 'live/room/token');
    expect(body, isEmpty);
    attempts++;
    throw ApiException(attempts == 1 ? 503 : 404);
  }
}

void main() {
  testWidgets('Retry checks authorization and stops on an ended room', (
    tester,
  ) async {
    final api = StreamApi();
    await tester.pumpWidget(
      MaterialApp(
        home: LiveView(
          api: api,
          id: 'room',
          title: 'Шууд худалдаа',
          onAdd: (_) => fail('Unavailable'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Камер, микрофон асаах'), findsNothing);
    await tester.tap(find.text('Дахин холбогдох'));
    await tester.pumpAndSettle();
    expect(find.text('Шууд дамжуулалт дууслаа.'), findsOneWidget);
    expect(find.text('Дахин холбогдох'), findsNothing);
    expect(find.text('Шууд чат'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    expect(api.attempts, 2);
  });
}

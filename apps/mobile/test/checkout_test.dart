import 'dart:async';

import 'package:buma_live/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class OrderApi extends Api {
  OrderApi({this.buyer = 'buyer', this.conflict = false}) {
    token = 'test';
    baseUrl = 'https://example.test';
  }
  final String buyer;
  final bool conflict;
  final submissions = <Data>[];

  @override
  Future<dynamic> request(String path, {Data? body}) async {
    if (path == 'me') return {'role': 'buyer', 'id': buyer};
    if (path == 'products')
      return [
        {'id': 'p1', 'name': 'Хонины ноос', 'price_mnt': 12000, 'stock': 2},
      ];
    if (path == 'live' || (path == 'orders' && body == null)) return [];
    if (path == 'orders') {
      submissions.add(body!);
      if (conflict) throw const ApiException(409);
      if (submissions.length == 1) throw TimeoutException('Lost response');
      return {'total_mnt': 12000, 'status': 'pending_payment'};
    }
    fail('Unexpected path $path');
  }
}

Future<void> order(WidgetTester tester, OrderApi api) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(BumaApp(api: api));
  await tester.pumpAndSettle();
  for (final label in ['Дэлгүүр', 'Сагсанд нэмэх', 'Сагс', 'Захиалах']) {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  testWidgets(
    'Restart recovers the same order only for its buyer and requires explicit retry',
    (tester) async {
      final api = OrderApi();
      await order(tester, api);
      expect(api.submissions, hasLength(1));
      expect(find.text('Дахин оролдох'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(BumaApp(api: OrderApi(buyer: 'other')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Миний бүртгэл'));
      await tester.pumpAndSettle();
      expect(find.text('Миний захиалга'), findsOneWidget);
      expect(find.text('Хонины ноос'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(BumaApp(api: api));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Миний бүртгэл'));
      await tester.pumpAndSettle();
      expect(find.text('12,000 ₮ × 1'), findsOneWidget);
      expect(api.submissions, hasLength(1));
      await tester.tap(find.text('Дахин оролдох'));
      await tester.pumpAndSettle();
      expect(api.submissions, hasLength(2));
      expect(api.submissions.first, equals(api.submissions.last));
      expect(find.text('Сагс хоосон байна'), findsOneWidget);
    },
  );

  testWidgets('Definite stock conflict leaves cart editable', (tester) async {
    await order(tester, OrderApi(conflict: true));
    await tester.tap(find.byTooltip('Барааг сагснаас хасах'));
    await tester.pumpAndSettle();
    expect(find.text('Сагс хоосон байна'), findsOneWidget);
  });
}

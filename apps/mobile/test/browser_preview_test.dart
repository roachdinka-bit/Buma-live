import 'package:buma_live/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Browser fixture opens directly, with no account, API, or order', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const BumaDesignPreview());
    await tester.pumpAndSettle();
    expect(find.text('Онцлох бүтээгдэхүүн'), findsOneWidget);
    expect(find.byTooltip('Серверийн тохиргоо'), findsNothing);
    await tester.tap(find.text('Шууд үзэх'));
    await tester.pumpAndSettle();
    expect(find.text('ЖИШЭЭ ДАМЖУУЛАЛТ'), findsOneWidget);
    await tester.tap(find.text('Сагсанд нэмэх'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Сагс'));
    await tester.pumpAndSettle();
    expect(find.text('120,000 ₮ × 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Захиалах'));
    await tester.pumpAndSettle();
    expect(find.text('Энэ бол загварын үзүүлэн. Захиалга илгээгээгүй.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

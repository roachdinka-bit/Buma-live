import 'dart:io';
import 'dart:ui' as ui;

import 'package:buma_live/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class FixtureApi extends Api {
  final bool unavailable;
  FixtureApi({this.unavailable = false});
  @override
  Future<dynamic> request(String path, {Data? body}) async {
    if (unavailable) throw StateError('Offline');
    return switch (path) {
      'live' => [
        {'id': 'room', 'title': 'Өлгийн шинэ цуглуулга'},
      ],
      'products' => [
        {'id': 'p1', 'name': 'Дулаан ноосон ороолт', 'price_mnt': 39000, 'stock': 4},
        {'id': 'p2', 'name': 'Арьсан жижиг цүнх', 'price_mnt': 89000, 'stock': 3},
      ],
      _ => throw StateError('Unexpected route: $path'),
    };
  }
}

class SellerFixtureApi extends Api {
  Data? submitted;
  @override
  Future<dynamic> request(String path, {Data? body}) async {
    switch (path) {
      case 'seller/products':
        if (body != null) {
          submitted = body;
          return {'id': 'source-product'};
        }
        return submitted == null ? [] : [
          {...submitted!, 'id': 'source-product', 'active': true,
            'supplier_provider': 'pinduoduo', 'supplier_url': submitted!['supplier_link']},
        ];
      case 'seller/live': case 'orders': return [];
      default: throw StateError('Unexpected route: $path');
    }
  }
}

const captureFontPath = String.fromEnvironment('BUMA_UI_FONT');
const iconFontPath = String.fromEnvironment('BUMA_ICON_FONT');

void main() {
  setUpAll(() async {
    if (iconFontPath.isNotEmpty && File(iconFontPath).existsSync()) {
      final icons = FontLoader('MaterialIcons');
      icons.addFont(Future.value(ByteData.sublistView(File(iconFontPath).readAsBytesSync())));
      await icons.load();
    }
    if (captureFontPath.isEmpty) return;
    final loader = FontLoader('PreviewSans');
    for (final path in [captureFontPath, captureFontPath.replaceFirst('.ttf', '-Bold.ttf')]) {
      if (File(path).existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
      }
    }
    await loader.load();
  });

  testWidgets('Approved seller can save and copy a private supplier reference', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = SellerFixtureApi();
    final messenger = tester.binding.defaultBinaryMessenger;
    String? clipboard;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(MaterialApp(home: AccountScreen(api: api, role: 'seller', onAdd: (_) {})));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Бараа нэмэх'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), 'Test product');
    await tester.enterText(fields.at(1), '9900');
    await tester.enterText(fields.at(2), '3');
    const link = 'https://mobile.yangkeduo.com/goods.html?goods_id=123456';
    await tester.enterText(fields.at(3), link);
    await tester.tap(find.text('Хадгалах'));
    await tester.pumpAndSettle();
    expect(api.submitted?['supplier_link'], link);
    expect(api.submitted?['price_mnt'], 9900);
    expect(api.submitted?['stock'], 3);
    expect(find.textContaining('Pinduoduo'), findsOneWidget);
    await tester.tap(find.byTooltip('Нийлүүлэгчийн холбоосыг хуулах'));
    await tester.pumpAndSettle();
    expect(clipboard, link);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(MaterialApp(key: const ValueKey('buyer'), home: AccountScreen(api: api, role: 'buyer', onAdd: (_) {})));
    await tester.pumpAndSettle();
    expect(find.text('Бараа нэмэх'), findsNothing);
    expect(find.byTooltip('Нийлүүлэгчийн холбоосыг хуулах'), findsNothing);
  });

  testWidgets('Live storefront, catalog, and cart work on a compact phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final capture = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: capture, child: BumaApp(api: FixtureApi(), fontFamily: captureFontPath.isEmpty ? null : 'PreviewSans')));
    await tester.pumpAndSettle();
    expect(find.text('Өлгийн шинэ цуглуулга'), findsWidgets);
    expect(find.text('Шууд үзэх'), findsOneWidget);
    await _capture(tester, capture, 'live');
    await tester.tap(find.widgetWithText(NavigationDestination, 'Дэлгүүр'));
    await tester.pumpAndSettle();
    expect(find.text('Дулаан ноосон ороолт'), findsOneWidget);
    expect(find.text('39,000 ₮'), findsOneWidget);
    await _capture(tester, capture, 'catalog');
    await tester.tap(find.widgetWithText(FilledButton, 'Сагсанд нэмэх').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Сагс'));
    await tester.pumpAndSettle();
    expect(find.text('39,000 ₮ × 1'), findsOneWidget);
    expect(find.text('Захиалах'), findsOneWidget);
    await tester.tap(find.byTooltip('Тоо нэмэх'));
    await tester.pumpAndSettle();
    expect(find.text('39,000 ₮ × 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Тоо хасах'));
    await tester.pumpAndSettle();
    expect(find.text('39,000 ₮ × 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Барааг сагснаас хасах'));
    await tester.pumpAndSettle();
    expect(find.text('Сагс хоосон байна'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('The Stitch preview works without a server and does not submit orders', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final capture = GlobalKey();
    final api = FixtureApi(unavailable: true);
    await tester.pumpWidget(RepaintBoundary(key: capture, child: BumaApp(
      api: api, fontFamily: captureFontPath.isEmpty ? null : 'PreviewSans',
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Загварын үзүүлэн'));
    await tester.pumpAndSettle();
    expect(find.text('ЗАГВАРЫН ҮЗҮҮЛЭН'), findsOneWidget);
    expect(find.text('Онцлох бүтээгдэхүүн'), findsOneWidget);
    await _capture(tester, capture, 'stitch-home');
    await tester.tap(find.text('Шууд үзэх'));
    await tester.pumpAndSettle();
    expect(find.text('ЖИШЭЭ ДАМЖУУЛАЛТ'), findsOneWidget);
    await _capture(tester, capture, 'stitch-live');
    await tester.tap(find.text('Сагсанд нэмэх'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Сагс'));
    await tester.pumpAndSettle();
    expect(find.text('120,000 ₮ × 1'), findsOneWidget);
    await _capture(tester, capture, 'stitch-cart');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Захиалах'));
    await tester.pumpAndSettle();
    expect(find.text('Энэ бол загварын үзүүлэн. Захиалга илгээгээгүй.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Offline state keeps browse and retry controls', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(BumaApp(api: FixtureApi(unavailable: true)));
    await tester.pumpAndSettle();
    expect(find.text('Холболт түр тасарлаа'), findsOneWidget);
    expect(find.text('Дахин оролдох'), findsOneWidget);
    expect(find.text('Дэлгүүр үзэх'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (!const bool.fromEnvironment('BUMA_UI_CAPTURE')) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final folder = Directory('build/buma-design-preview')..createSync(recursive: true);
      File('${folder.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

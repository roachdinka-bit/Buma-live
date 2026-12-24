part of 'main.dart';

abstract final class _BumaColor {
  static const ink = Color(0xff172039);
  static const muted = Color(0xff586378);
  static const paper = Color(0xfffafaf8);
  static const surface = Color(0xffffffff);
  static const line = Color(0xffe4e6ee);
  static const accent = Color(0xff1e3a8a);
  static const blush = Color(0xffedf1fc);
  static const rose = Color(0xfff5a623);
  static const price = Color(0xff865405);
  static const red = Color(0xffc72735);
  static const video = Color(0xff10182a);
}

const _cashmereArt = 'assets/stitch_v2/cashmere.jpg';
const _ceramicsArt = 'assets/stitch_v2/ceramics.jpg';

ThemeData _bumaTheme(String? fontFamily) {
  final scheme = ColorScheme.fromSeed(seedColor: _BumaColor.accent).copyWith(
    primary: _BumaColor.accent,
    onPrimary: Colors.white,
    surface: _BumaColor.surface,
    onSurface: _BumaColor.ink,
    onSurfaceVariant: _BumaColor.muted,
    outlineVariant: _BumaColor.line,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: _BumaColor.paper,
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      backgroundColor: _BumaColor.paper,
      foregroundColor: _BumaColor.ink,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 20,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: _BumaColor.surface,
      indicatorColor: _BumaColor.blush,
      height: 68,
      elevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: _BumaColor.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _BumaColor.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _BumaColor.line)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Buma Live',
    excludeSemantics: true,
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: _BumaColor.ink, borderRadius: BorderRadius.circular(11)),
        child: const Icon(Icons.play_arrow_rounded, color: Color(0xfffbd790), size: 24),
      ),
      const SizedBox(width: 10),
      const Flexible(child: Text('BuMa', overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 24, color: _BumaColor.accent, fontWeight: FontWeight.w900, letterSpacing: -1.1))),
      const Padding(padding: EdgeInsets.only(left: 3, top: 10), child: Icon(Icons.circle, size: 6, color: _BumaColor.rose)),
    ]),
  );
}

class _SectionHeading extends StatelessWidget {
  final String eyebrow, title;
  final String? subtitle;
  final VoidCallback? onRefresh;
  final String refreshLabel;
  final IconData refreshIcon;
  const _SectionHeading({required this.eyebrow, required this.title, this.subtitle, this.onRefresh, this.refreshLabel = 'Шинэчлэх', this.refreshIcon = Icons.refresh_rounded});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(eyebrow, style: const TextStyle(color: _BumaColor.accent, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.7)),
          const SizedBox(height: 4),
          Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -.6))),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: const TextStyle(color: _BumaColor.muted)),
          ],
        ]),
      ),
      if (onRefresh != null)
        IconButton(onPressed: onRefresh, tooltip: refreshLabel, icon: Icon(refreshIcon)),
    ],
  );
}

class _LiveHero extends StatelessWidget {
  final Data? featured;
  final VoidCallback? onWatch;
  final VoidCallback onBrowse;
  final bool demo, setup;
  const _LiveHero({required this.featured, required this.onWatch, required this.onBrowse, this.setup = false, this.demo = false});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(19),
    child: Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: _BumaColor.video)),
        Positioned.fill(child: Image.asset(_cashmereArt, fit: BoxFit.cover, alignment: const Alignment(0, -.16),
          excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink())),
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .4, 1],
          colors: [Color(0x77091226), Color(0x16091226), Color(0xf7131f3c)],
        )))),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 258),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Pill(
                  label: demo ? 'ЗАГВАРЫН ҮЗҮҮЛЭН' : featured == null ? 'BUMA LIVE' : 'ОДОО ШУУД',
                  live: featured != null && !demo, onDark: true,
                ),
                const SizedBox(height: 82),
                Text(demo || featured == null ? 'Шууд худалдаа' : featured!['title'].toString(),
                  maxLines: 3, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900, letterSpacing: -.65, height: 1.08)),
                const SizedBox(height: 5),
                Text(demo ? 'Шууд үзээд, бараагаа сонго.' : featured == null ? 'Шууд худалдааны танилцуулга' : 'Танилцуулгын зураг',
                  style: const TextStyle(color: Color(0xffeef1fa), fontWeight: FontWeight.w600, fontSize: 12)),
                const SizedBox(height: 11),
                FilledButton.icon(
                  onPressed: onWatch ?? onBrowse,
                  icon: Icon(featured == null ? Icons.storefront_outlined : Icons.play_arrow_rounded, size: 20),
                  label: Text(setup ? 'Загварын үзүүлэн' : featured == null ? 'Дэлгүүр үзэх' : 'Шууд үзэх'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _BroadcastLines extends CustomPainter {
  const _BroadcastLines();
  @override
  void paint(Canvas canvas, Size size) {
    final point = Offset(size.width * .93, size.height * .40);
    final stroke = Paint()..style = PaintingStyle.stroke..strokeWidth = 1
      ..color = const Color(0x4299b0f1);
    for (final radius in [27.0, 44.0, 64.0, 87.0, 113.0, 142.0]) {
      canvas.drawCircle(point, radius, stroke);
    }
    canvas.drawCircle(point, 4, Paint()..color = const Color(0x66f5a623));
  }
  @override bool shouldRepaint(_BroadcastLines oldDelegate) => false;
}

class _Pill extends StatelessWidget {
  final String label;
  final bool live, onDark;
  const _Pill({required this.label, this.live = false, this.onDark = false});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: onDark ? const Color(0xc8172039) : _BumaColor.blush,
      border: onDark ? Border.all(color: const Color(0x55ffffff)) : null,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (live) ...[
          Icon(Icons.circle, color: const Color(0xffff5c68), size: 7),
          const SizedBox(width: 6),
        ],
        Flexible(child: Text(label, style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.w800, color: onDark ? Colors.white : _BumaColor.accent))),
      ]),
    ),
  );
}

class _Surface extends StatelessWidget {
  final Widget child;
  const _Surface({required this.child});
  @override
  Widget build(BuildContext context) => Material(
    color: _BumaColor.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: _BumaColor.line)),
    child: child,
  );
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  const _IconTile({required this.icon});
  @override
  Widget build(BuildContext context) => Container(
    width: 42, height: 42,
    decoration: BoxDecoration(color: _BumaColor.blush, borderRadius: BorderRadius.circular(13)),
    child: Icon(icon, color: _BumaColor.accent, size: 22),
  );
}

class _LiveCard extends StatelessWidget {
  final Data item;
  final VoidCallback onTap;
  const _LiveCard({required this.item, required this.onTap});
  @override
  Widget build(BuildContext context) => _Surface(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      leading: const _IconTile(icon: Icons.live_tv_outlined),
      title: Text(item['title'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: const Text('●  Одоо шууд', style: TextStyle(color: _BumaColor.red, fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.arrow_forward_rounded, color: _BumaColor.accent),
      onTap: onTap,
    ),
  );
}

class _ProductArt extends StatelessWidget {
  final String? path;
  final String name;
  const _ProductArt({this.path, this.name = ''});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: path == null
      ? _ProductInitials(name)
      : Image.asset(path!, fit: BoxFit.cover, excludeFromSemantics: true,
          errorBuilder: (_, _, _) => _ProductInitials(name)),
  );
}

// Give products without photos a distinct identity without implying a demo
// photograph depicts an actual seller's stock.
class _ProductInitials extends StatelessWidget {
  const _ProductInitials(this.name);
  final String name;
  static const palettes = [
    [Color(0xffe5ecff), Color(0xffbac9f0), Color(0xff25427b)],
    [Color(0xfffff2dc), Color(0xffefd2a7), Color(0xff754722)],
    [Color(0xffe3f4ed), Color(0xffbadbd5), Color(0xff16575b)],
    [Color(0xfffce9e5), Color(0xffebc5c3), Color(0xff743d47)],
  ];

  @override
  Widget build(BuildContext context) {
    final words = name.split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
    final mark = words.take(2).map((word) => word.characters.first).join().toUpperCase();
    final colors = palettes[name.runes.fold(0, (n, code) => n + code) % palettes.length];
    return ExcludeSemantics(child: DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors.take(2).toList(),
      )),
      child: CustomPaint(painter: const _BroadcastLines(), child: Center(
        child: FractionallySizedBox(widthFactor: .58, heightFactor: .48,
          child: FittedBox(child: Text(mark, style: TextStyle(
            color: colors.last, fontWeight: FontWeight.w900, letterSpacing: -.8,
          ))),
        ),
      )),
    ));
  }
}

class _ProductCard extends StatelessWidget {
  final Data item;
  final VoidCallback onAdd;
  final bool compact, demo;
  const _ProductCard({required this.item, required this.onAdd, this.compact = false, this.demo = false});
  @override
  Widget build(BuildContext context) {
    final stock = item['stock'] as int? ?? 0;
    return _Surface(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: AspectRatio(aspectRatio: 1.18, child: _ProductArt(name: item['name'].toString(), path: demo ? item['art'] as String? : null)),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item['name'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(money(item['price_mnt']), style: const TextStyle(color: _BumaColor.price, fontSize: 16, fontWeight: FontWeight.w900)),
          if (compact)
            Align(alignment: Alignment.centerRight, child: IconButton.filledTonal(
              tooltip: 'Сагсанд нэмэх', onPressed: stock > 0 ? onAdd : null,
              icon: const Icon(Icons.add_shopping_cart_rounded, size: 19),
            )),
          if (!compact) ...[
            const SizedBox(height: 2),
            Text(stock > 0 ? 'Үлдэгдэл: $stock' : 'Дууссан', style: const TextStyle(color: _BumaColor.muted, fontSize: 12)),
            const SizedBox(height: 7),
            SizedBox(width: double.infinity, child: FilledButton.tonal(
              onPressed: stock > 0 ? onAdd : null,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 5), foregroundColor: _BumaColor.accent, backgroundColor: _BumaColor.blush),
              child: Text(stock > 0 ? 'Сагсанд нэмэх' : 'Дууссан', textAlign: TextAlign.center),
            )),
          ],
        ]),
      ),
    ]));
  }
}

class _StatusPanel extends StatelessWidget {
  final IconData icon;
  final String title, description;
  final String? action;
  final VoidCallback? onAction;
  const _StatusPanel({required this.icon, required this.title, required this.description, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => _Surface(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _IconTile(icon: icon),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(description, style: const TextStyle(color: _BumaColor.muted)),
        if (action != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onAction, child: Text(action!)),
        ],
      ]),
    ),
  );
}

class _StitchDemoApi extends Api {
  static const products = <Data>[
    {'id': 'sample-knit', 'name': 'Ноолууран цамц', 'price_mnt': 120000, 'stock': 5, 'art': _cashmereArt},
    {'id': 'sample-cup', 'name': 'Шаазан аяга', 'price_mnt': 45000, 'stock': 8, 'art': _ceramicsArt},
  ];

  @override
  Future<dynamic> request(String path, {Data? body}) async => switch (path) {
    'live' => const [{'id': 'sample-live', 'title': 'Монгол урлалын булан'}],
    'products' => products,
    _ => throw StateError('Demo does not access the server.'),
  };
}

class _LiveChatBubble extends StatelessWidget {
  final String text;
  const _LiveChatBubble({required this.text});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: const Color(0xe6161d32), borderRadius: BorderRadius.circular(10)),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.22))),
  );
}

class _StitchLiveDemo extends StatelessWidget {
  final VoidCallback onAdd;
  const _StitchLiveDemo({required this.onAdd});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _BumaColor.video,
    appBar: AppBar(
      backgroundColor: _BumaColor.video,
      foregroundColor: Colors.white,
      title: const Text('Шууд худалдааны үзүүлэн'),
    ),
    body: SafeArea(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(19), child: Stack(children: [
          const AspectRatio(aspectRatio: .9, child: _ProductArt(path: _cashmereArt)),
          const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0x250a111e), Color(0x000a111e), Color(0xd910182a)],
          )))),
          const Positioned(left: 12, top: 12, child: _Pill(label: 'ЖИШЭЭ ДАМЖУУЛАЛТ', onDark: true)),
          const Positioned(left: 12, right: 22, bottom: 12, child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LiveChatBubble(text: 'Болормаа: Энэ цамц ямар хэмжээтэй вэ?'),
              SizedBox(height: 5),
              _LiveChatBubble(text: 'Тэмүүлэн: Цагаан өнгө нь гоё харагдаж байна.'),
            ],
          )),
        ])),
        const SizedBox(height: 12),
        _Surface(child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            const SizedBox(width: 64, height: 81, child: _ProductArt(path: _cashmereArt)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Ноолууран цамц', style: TextStyle(fontWeight: FontWeight.w900)),
              Text(money(120000), style: const TextStyle(color: _BumaColor.price, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              FilledButton(onPressed: onAdd, child: const Text('Сагсанд нэмэх')),
            ])),
          ]),
        )),
      ],
    )),
  );
}

part of 'main.dart';

abstract final class _BumaColor {
  static const ink = Color(0xff261821);
  static const muted = Color(0xff685962);
  static const paper = Color(0xfffbf8f4);
  static const surface = Color(0xfffffdfb);
  static const line = Color(0xffe9dfe4);
  static const accent = Color(0xff8d2454);
  static const blush = Color(0xfff7e9ef);
  static const rose = Color(0xffffb6cc);
}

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
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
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
        child: const Icon(Icons.play_arrow_rounded, color: _BumaColor.rose, size: 24),
      ),
      const SizedBox(width: 10),
      const Flexible(child: Text('BUMA', overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -1.1))),
    ]),
  );
}

class _SectionHeading extends StatelessWidget {
  final String eyebrow, title;
  final String? subtitle;
  final VoidCallback? onRefresh;
  const _SectionHeading({required this.eyebrow, required this.title, this.subtitle, this.onRefresh});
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
        IconButton(onPressed: onRefresh, tooltip: 'Шинэчлэх', icon: const Icon(Icons.refresh_rounded)),
    ],
  );
}

class _LiveHero extends StatelessWidget {
  final Data? featured;
  final VoidCallback? onWatch;
  final VoidCallback onBrowse;
  const _LiveHero({required this.featured, required this.onWatch, required this.onBrowse});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(26),
    child: Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xff2a1725), Color(0xff51213b), Color(0xff76284d)],
          ))),
        ),
        const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BroadcastLines()))),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 21),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Pill(label: featured == null ? 'BUMA LIVE' : 'ОДОО ШУУД', live: featured != null, onDark: true),
              const SizedBox(height: 14),
              Text(featured?['title']?.toString() ?? 'Шууд үз.\nШууд сонго.',
                maxLines: 3, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.8, height: 1.07)),
              if (featured == null) ...[
                const SizedBox(height: 9),
                const Text('Дамжуулалт дундаас бараагаа сонгоорой.', style: TextStyle(color: Color(0xffffe1ea), height: 1.35)),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onWatch ?? onBrowse,
                icon: Icon(featured == null ? Icons.storefront_outlined : Icons.play_arrow_rounded, size: 20),
                label: Text(featured == null ? 'Дэлгүүр үзэх' : 'Шууд үзэх'),
                style: FilledButton.styleFrom(foregroundColor: _BumaColor.ink, backgroundColor: _BumaColor.rose),
              ),
            ],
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
      ..color = const Color(0x33ffc1d7);
    for (final radius in [27.0, 44.0, 64.0, 87.0, 113.0, 142.0]) {
      canvas.drawCircle(point, radius, stroke);
    }
    canvas.drawCircle(point, 4, Paint()..color = const Color(0x66ffc1d7));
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
      color: onDark ? const Color(0x335f3a54) : _BumaColor.blush,
      border: onDark ? Border.all(color: const Color(0x55ffc1d7)) : null,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (live) ...[
          Icon(Icons.circle, color: onDark ? _BumaColor.rose : _BumaColor.accent, size: 7),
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
      subtitle: const Text('●  Одоо шууд', style: TextStyle(color: _BumaColor.accent, fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.arrow_forward_rounded, color: _BumaColor.accent),
      onTap: onTap,
    ),
  );
}

class _ProductCard extends StatelessWidget {
  final Data item;
  final VoidCallback onAdd;
  const _ProductCard({required this.item, required this.onAdd});
  @override
  Widget build(BuildContext context) {
    final stock = item['stock'] as int? ?? 0;
    return _Surface(child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(colors: [Color(0xfff7e9ef), Color(0xfff8ecdf)]),
          ),
          child: const Icon(Icons.shopping_bag_outlined, color: _BumaColor.accent, size: 27),
        ),
        const SizedBox(height: 11),
        Text(item['name'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(money(item['price_mnt']), style: const TextStyle(color: _BumaColor.ink, fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(stock > 0 ? 'Үлдэгдэл: $stock' : 'Дууссан', style: const TextStyle(color: _BumaColor.muted, fontSize: 12)),
        const SizedBox(height: 7),
        SizedBox(width: double.infinity, child: FilledButton.tonal(
          onPressed: stock > 0 ? onAdd : null,
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), foregroundColor: _BumaColor.accent, backgroundColor: _BumaColor.blush),
          child: Text(stock > 0 ? 'Сагсанд нэмэх' : 'Дууссан', textAlign: TextAlign.center),
        )),
      ]),
    ));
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

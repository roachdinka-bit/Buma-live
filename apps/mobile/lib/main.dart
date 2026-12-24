import 'dart:convert';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'premium_ui.dart';

part 'server.dart';
part 'live_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final saved = await SharedPreferencesAsync().getString(_serverKey);
  final api = Api()..baseUrl = serverOrigin(saved ?? '') ?? serverOrigin(apiUrl) ?? '';
  runApp(BumaApp(api: api));
}

String money(Object? value) {
  final digits = value.toString();
  final grouped = digits.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return '$grouped ₮';
}
typedef Data = Map<String,dynamic>;

String statusLabel(Object? value) => switch (value) {
  'pending_payment' => 'Төлбөр хүлээгдэж байна',
  'paid' => 'Төлбөр төлсөн',
  'cancelled' => 'Цуцлагдсан',
  'fulfilled' => 'Хүргэгдсэн',
  'live' => 'Шууд',
  'ended' => 'Дууссан',
  'draft' => 'Ноорог',
  'buyer' => 'Худалдан авагч',
  'seller' => 'Худалдагч',
  'admin' => 'Админ',
  _ => 'Тодорхойгүй',
};

class ApiException implements Exception {
  final int status;
  const ApiException(this.status);
}

class Api {
  String? token;
  String baseUrl=apiUrl;
  Future<dynamic> request(String path, {Data? body}) async {
    if (baseUrl.isEmpty) throw StateError('No server configured');
    final uri = Uri.parse('$baseUrl/$path');
    final headers = {'Content-Type':'application/json', if(token != null) 'Authorization':'Bearer $token'};
    final coldStart = path == 'products' || path == 'live' || path.startsWith('auth/');
    final res = await (body == null
        ? http.get(uri, headers: headers)
        : http.post(uri, headers:headers, body:jsonEncode(body)))
        .timeout(Duration(seconds: coldStart ? 90 : 15));
    if (res.statusCode == 401 && headers['Authorization'] == 'Bearer $token') token = null;
    if (res.statusCode < 200 || res.statusCode >= 300) throw ApiException(res.statusCode);
    return jsonDecode(utf8.decode(res.bodyBytes));
  }
  Future<void> authenticate(String email,String password,bool register) async {
    final result = await request(register?'auth/register':'auth/login',body:{'email':email,'password':password});
    token = result['accessToken'] as String;
  }
}

class BumaApp extends StatelessWidget {
  final Api? api;
  final String? fontFamily;
  const BumaApp({super.key, this.api, this.fontFamily});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner:false, title:'BUMA LIVE',
    theme: _bumaTheme(fontFamily),
    home: Home(api: api),
  );
}
class Home extends StatefulWidget {
  final Api? api;
  final bool demo;
  const Home({super.key, this.api, this.demo = false});
  @override State<Home> createState()=>_HomeState();
}
class _HomeState extends State<Home> {
  late final api = widget.api ?? Api();
  final cart=<String,Data>{};
  String orderKey=const Uuid().v4();
  bool submitting=false;
  bool retryLocked=false;
  int page=0;
  late Future<dynamic> feed = api.request('live');
  Future<List<Data>>? featuredProducts;

  Future<List<Data>> _getHighlights() async {
    try {
      final result = await api.request('products') as List;
      return result.take(4).map((item) => Map<String, dynamic>.from(item as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  void select(int index) => setState(() {
    ScaffoldMessenger.of(context).clearSnackBars();
    page = index;
    if (index < 2 && (widget.demo || api.baseUrl.isNotEmpty)) feed = api.request(index == 0 ? 'live' : 'products');
    if (index == 0) featuredProducts = null;
  });

  void openDemo() {
    Navigator.push<void>(context, MaterialPageRoute(
      builder: (_) => Home(api: _StitchDemoApi(), demo: true),
    ));
  }
  void notice(String text) {if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  void add(Data item) {
    if (submitting || retryLocked) {
      notice('Өмнөх захиалгын төлөвийг шалгана уу');
      return;
    }
    final id = (item['product_id'] ?? item['id']) as String;
    final quantity = (cart[id]?['quantity'] as int? ?? 0) + 1;
    final stock = item['stock'] as int? ?? 0;
    if (quantity > 100 || quantity > stock) {
      notice('Үлдэгдэл хүрэлцэхгүй байна.');
      return;
    }
    setState(() {
      cart[id] = {
        'product_id': id, 'name': item['name'], 'price_mnt': item['price_mnt'],
        'quantity': quantity, 'stock': stock, if (widget.demo) 'art': item['art'],
      };
      orderKey = const Uuid().v4();
    });
    notice('Сагсанд нэмлээ.');
  }
  void changeQuantity(Data item, int delta) {
    if (submitting || retryLocked) return;
    final next = (item['quantity'] as int) + delta;
    final id = item['product_id'] as String;
    if (next > 100 || next > (item['stock'] as int)) return;
    setState(() {
      if (next <= 0) {
        cart.remove(id);
      } else {
        cart[id] = {...item, 'quantity': next};
      }
      orderKey = const Uuid().v4();
    });
  }
  Future<bool> signIn() async {
    if (api.baseUrl.isEmpty) { await configureServer(); return false; }
    if(api.token!=null) return true;
    final ok=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>Login(api:api)));
    if(mounted) setState((){});
    return ok==true;
  }
  // Each device keeps one unresolved order per server and authenticated buyer.
  // Store no passwords or bearer tokens. Never submit a restored cart automatically.
  String? pendingOwner;

  Future<bool> restoreOrder(String owner) async {
    final raw = await SharedPreferencesAsync().getString(owner);
    if (!mounted || raw == null) return false;
    final saved = jsonDecode(raw) as Data;
    if (retryLocked && pendingOwner == owner && saved['key'] == orderKey) return false;
    final lines = Map<String, Data>.from(saved['cart'] as Map);
    setState(() {
      orderKey = saved['key'] as String;
      cart..clear()..addAll(lines);
      pendingOwner = owner;
      retryLocked = true;
      page = 2;
    });
    ScaffoldMessenger.of(context).clearSnackBars();
    return true;
  }

  Future<void> checkout() async {
    if (submitting || cart.isEmpty) return;
    if (widget.demo) {
      notice('Энэ бол загварын үзүүлэн. Захиалга илгээгээгүй.');
      return;
    }
    setState(() => submitting = true);
    try {
      if (!await signIn() || !mounted) return;
      final me = await api.request('me');
      if (!mounted) return;
      if (me['role'] != 'buyer') {
        notice('Худалдан авагчийн бүртгэлээр нэвтэрнэ үү.');
        return;
      }
      final owner = 'order.${api.baseUrl}.${me['id']}';
      if (pendingOwner != null && pendingOwner != owner) {
        notice('Өмнөх захиалгыг хийсэн бүртгэлээрээ нэвтэрнэ үү.');
        return;
      }
      if (await restoreOrder(owner) || !mounted) return;
      final storage = SharedPreferencesAsync();
      await storage.setString(owner, jsonEncode({'key':orderKey,'cart':cart}));
      if (!mounted) return;
      setState(() {
        pendingOwner = owner;
        retryLocked = true;
      });
      final items = [
        for (final line in cart.values)
          {'product_id': line['product_id'], 'quantity': line['quantity']},
      ];
      Data result;
      try {
        result = await api.request('orders', body: {'idempotency_key':orderKey,'items':items}) as Data;
      } on ApiException catch (failure) {
        if (![400, 403, 409].contains(failure.status)) rethrow;
        await storage.remove(owner);
        if (!mounted) return;
        setState(() {
          retryLocked = false;
          pendingOwner = null;
          orderKey = const Uuid().v4();
        });
        notice('Захиалга хүлээн авсангүй. Барааны үлдэгдэл болон сагсаа шалгана уу.');
        return;
      }
      await storage.remove(owner);
      if (!mounted) return;
      setState(() {
        cart.clear();
        orderKey = const Uuid().v4();
        retryLocked = false;
        pendingOwner = null;
      });
      notice(result['status'] == 'cancelled'
        ? 'Энэ захиалга цуцлагдсан байна.'
        : 'Захиалга бүртгэгдлээ. ${money(result['total_mnt'])} · ${statusLabel(result['status'])}');
    } catch (_) {
      if (!retryLocked) notice('Захиалга илгээж чадсангүй. Дахин оролдоно уу.');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }
  Future<void> configureServer() async {
    if(submitting||retryLocked){notice('Өмнөх захиалгыг шалгана уу');return;}
    final chosen = await showDialog<String>(
      context: context, builder: (_) => _ServerDialog(api.baseUrl),
    );
    if (!mounted || chosen == null || chosen == api.baseUrl) return;
    setState(() {
      api.baseUrl = chosen;
      api.token = null;
      cart.clear();
      orderKey = const Uuid().v4();
      page = 0;
      featuredProducts = null;
      feed = api.request('live');
    });
    notice('Сервер холбогдлоо. Дахин нэвтэрнэ үү.');
  }
  Future<void> openAccount() async {
    if (submitting || !await signIn() || !mounted) return;
    try {
      final me = await api.request('me');
      if (me['role'] == 'buyer' && !retryLocked &&
          await restoreOrder('order.${api.baseUrl}.${me['id']}')) return;
      if(!mounted)return;
      final logout = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) =>
        AccountScreen(api:api, role:me['role'].toString(), onAdd:add)));
      if (!mounted) return;
      if (logout == true) {
        api.token = null;
        cart.clear();
        orderKey = const Uuid().v4();
        pendingOwner = null;
        retryLocked = false;
      }
      select(page);
    } catch(_){api.token=null;if(mounted){setState((){});notice('Дахин нэвтэрнэ үү');}}
  }
  Future<void> openLive(Data item) async {
    if (widget.demo) {
      await Navigator.push<void>(context, MaterialPageRoute(builder: (_) =>
        _StitchLiveDemo(onAdd: () => add(_StitchDemoApi.products.first)),
      ));
      return;
    }
    if(!await signIn()||!mounted)return;
    await Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>LiveView(api:api,id:item['id'] as String,title:item['title'].toString(),onAdd:add)));
    if (mounted) select(page);
  }
  @override
  Widget build(BuildContext context) {
    final cartUnits = cart.values.fold<int>(0, (sum, item) => sum + (item['quantity'] as int));
    return Scaffold(
      appBar: AppBar(
        title: const _Wordmark(),
        actions: [
          if (widget.demo) const Padding(padding: EdgeInsets.only(right: 12), child: Center(child: _Pill(label: 'ҮЗҮҮЛЭН'))),
          if (!widget.demo) IconButton(onPressed: openDemo, tooltip: 'Загварын үзүүлэн', icon: const Icon(Icons.auto_awesome_outlined)),
          if (!widget.demo) IconButton(onPressed: configureServer, tooltip: 'Серверийн тохиргоо', icon: const Icon(Icons.tune_rounded)),
          if (!widget.demo) IconButton(
            onPressed: openAccount,
            tooltip: 'Миний бүртгэл',
            icon: Icon(api.token == null ? Icons.person_outline_rounded : Icons.account_circle_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: page == 2 ? cartView() : _storefront(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: page,
        onDestinationSelected: select,
        destinations: [
          const NavigationDestination(icon: Icon(Icons.live_tv_outlined), selectedIcon: Icon(Icons.live_tv_rounded), label: 'Шууд'),
          const NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront_rounded), label: 'Дэлгүүр'),
          NavigationDestination(
            icon: Badge.count(isLabelVisible: cartUnits > 0, count: cartUnits, child: const Icon(Icons.shopping_bag_outlined)),
            selectedIcon: Badge.count(isLabelVisible: cartUnits > 0, count: cartUnits, child: const Icon(Icons.shopping_bag_rounded)),
            label: 'Сагс',
          ),
        ],
      ),
    );
  }

  Widget _storefront() {
    if (!widget.demo && api.baseUrl.isEmpty) {
      return ListView(padding: const EdgeInsets.all(20), children: [
        _LiveHero(featured: null, onWatch: null, onBrowse: openDemo, setup: true),
        const SizedBox(height: 18),
        _StatusPanel(
          icon: Icons.dns_outlined, title: 'Туршилтын сервер',
          description: 'Шууд худалдаа үзэхийн тулд серверээ холбоно уу.',
          action: 'Сервер холбох', onAction: configureServer,
        ),
      ]);
    }
    final isLive = page == 0;
    if (isLive) featuredProducts ??= _getHighlights();
    return FutureBuilder<dynamic>(
      key: ValueKey(isLive),
      future: feed,
      builder: (context, snapshot) {
        final ready = snapshot.connectionState == ConnectionState.done;
        final items = (ready && !snapshot.hasError ? snapshot.data as List? : null)
            ?.map((entry) => Map<String, dynamic>.from(entry as Map))
            .toList() ?? <Data>[];
        return RefreshIndicator(
          onRefresh: () async {
            select(page);
            try { await feed; } catch (_) { /* The feed shows its own error state. */ }
          },
          child: ListView(
            key: PageStorageKey(isLive ? 'live-feed' : 'store-feed'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isLive) ...[
                        _LiveHero(
                          featured: items.isEmpty ? null : items.first,
                          onWatch: items.isEmpty ? null : () => openLive(items.first),
                          onBrowse: () => select(1),
                          demo: widget.demo,
                        ),
                        const SizedBox(height: 21),
                        FutureBuilder<List<Data>>(
                          future: featuredProducts,
                          builder: (context, snap) {
                            final products = snap.data ?? [];
                            if (products.isEmpty) return const SizedBox.shrink();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _SectionHeading(
                                  eyebrow: 'BUMA SHOP', title: 'Онцлох бүтээгдэхүүн',
                                  onRefresh: () => select(1),
                                  refreshLabel: 'Бүх бараа үзэх',
                                  refreshIcon: Icons.arrow_forward_rounded,
                                ),
                                const SizedBox(height: 12),
                                _productGrid(products.take(2).toList(), compact: true),
                                const SizedBox(height: 27),
                              ],
                            );
                          },
                        ),
                      ],
                      if (!(widget.demo && isLive)) _SectionHeading(
                        eyebrow: isLive ? 'BUMA LIVE' : 'BUMA SHOP',
                        title: isLive ? 'Шууд худалдаа' : 'Дэлгүүр',
                        subtitle: isLive ? null : 'Бараагаа сонгоод сагсандаа нэмээрэй.',
                        onRefresh: () => select(page),
                      ),
                      const SizedBox(height: 14),
                      if (!ready)
                        const LinearProgressIndicator(minHeight: 3, semanticsLabel: 'Мэдээлэл уншиж байна')
                      else if (snapshot.hasError)
                        _StatusPanel(
                          icon: Icons.cloud_off_outlined,
                          title: 'Холболт түр тасарлаа',
                          description: 'Сүлжээгээ шалгаад дахин оролдоорой.',
                          action: 'Дахин оролдох',
                          onAction: () => select(page),
                        )
                      else if (items.isEmpty)
                        _StatusPanel(
                          icon: isLive ? Icons.live_tv_outlined : Icons.inventory_2_outlined,
                          title: isLive ? 'Одоогоор шууд дамжуулалтгүй' : 'Одоогоор бараа алга',
                          description: isLive ? 'Шинэ шууд худалдаа эхлэхэд энд харагдана.' : 'Шинээр нэмэгдсэн бараа энд харагдана.',
                        )
                      else if (isLive)
                        ...items.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _LiveCard(item: item, onTap: () => openLive(item)),
                        ))
                      else
                        _productGrid(items),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _productGrid(List<Data> items, {bool compact = false}) => LayoutBuilder(
    builder: (context, limits) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final columns = scale > 1.25 ? 1 : limits.maxWidth >= 650 && !compact ? 3 : limits.maxWidth >= 315 ? 2 : 1;
      const spacing = 12.0;
      final width = (limits.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(spacing: spacing, runSpacing: spacing, children: [
        for (final item in items)
          SizedBox(width: width, child: _ProductCard(
            item: item, onAdd: () => add(item), demo: widget.demo, compact: compact,
          )),
      ]);
    },
  );

  Widget cartView() {
    final total = cart.values.fold<int>(0, (sum, item) => sum + (item['price_mnt'] as int) * (item['quantity'] as int));
    final canChange = !submitting && !retryLocked;
    final summary = _Surface(child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
          const Text('Нийт дүн', style: TextStyle(color: _BumaColor.muted, fontWeight: FontWeight.w700)),
          Text(money(total), style: const TextStyle(color: _BumaColor.price, fontSize: 24, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: submitting ? null : checkout,
          child: Text(submitting ? 'Уншиж байна…' : retryLocked ? 'Дахин оролдох' : 'Захиалах'),
        ),
        const SizedBox(height: 8),
        Text(
          widget.demo ? 'Энэ бол жишээ. Захиалга илгээхгүй.' : 'Эцсийн үнийг сервер баталгаажуулна. Онлайн төлбөр хараахан идэвхгүй.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _BumaColor.muted, fontSize: 12),
        ),
      ]),
    ));
    final lines = <Widget>[
      const _SectionHeading(eyebrow: 'BUMA SHOP', title: 'Миний сагс'),
      const SizedBox(height: 15),
      if (retryLocked && !submitting)
        const Padding(padding: EdgeInsets.only(bottom: 16), child: _StatusPanel(
          icon: Icons.history_rounded, title: 'Захиалгын төлөв тодорхойгүй',
          description: 'Өмнөх захиалгаа шалгаад дахин оролдоно уу. Нэг захиалга давхар бүртгэгдэхгүй.',
        )),
      if (cart.isEmpty)
        _StatusPanel(icon: Icons.shopping_bag_outlined, title: 'Сагс хоосон байна',
          description: 'Дэлгүүрээс дуртай бараагаа сонгоорой.', action: 'Дэлгүүр үзэх', onAction: () => select(1)),
      for (final item in cart.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _Surface(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 65, height: 79, child: _ProductArt(name: item['name'].toString(), path: widget.demo ? item['art'] as String? : null)),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text('${money(item['price_mnt'])} × ${item['quantity']}', style: const TextStyle(color: _BumaColor.price, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                  IconButton(tooltip: 'Тоо хасах', icon: const Icon(Icons.remove_rounded),
                    onPressed: canChange ? () => changeQuantity(item, -1) : null),
                  Text(item['quantity'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(tooltip: 'Тоо нэмэх', icon: const Icon(Icons.add_rounded),
                    onPressed: canChange && (item['quantity'] as int) < (item['stock'] as int)
                      && (item['quantity'] as int) < 100 ? () => changeQuantity(item, 1) : null),
                ]),
              ])),
              IconButton(
                tooltip: 'Барааг сагснаас хасах',
                onPressed: canChange ? () => changeQuantity(item, -(item['quantity'] as int)) : null,
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ]),
          )),
        ),
    ];
    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 700),
      child: LayoutBuilder(builder: (context, limits) {
        final sticky = cart.isNotEmpty && limits.maxHeight > 480 &&
          MediaQuery.textScalerOf(context).scale(16) <= 21;
        return Column(children: [
          Expanded(child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            children: [...lines, if (cart.isNotEmpty && !sticky) summary],
          )),
          if (sticky) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: summary),
        ]);
      }),
    ));
  }
}

class Login extends StatefulWidget {
  final Api api;
  const Login({super.key,required this.api});
  @override State<Login> createState()=>_LoginState();
}
class _LoginState extends State<Login> {
  final email=TextEditingController(),password=TextEditingController();
  bool busy=false,register=false;
  String? error;
  Future<void> submit() async {
    setState((){busy=true;error=null;});
    try {await widget.api.authenticate(email.text,password.text,register);if(mounted)Navigator.pop(context,true);}
    catch(_){if(mounted)setState(()=>error='Нэвтрэх боломжгүй. Мэдээллээ шалгана уу.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override void dispose(){email.dispose();password.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(register?'Бүртгүүлэх':'Нэвтрэх')),body:ListView(padding:const EdgeInsets.all(24),children:[
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Имэйл')),
    TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Нууц үг (12+ тэмдэгт)')),
    if(error!=null)Text(error!),
    const SizedBox(height:16),
    FilledButton(onPressed:busy?null:submit,child:Text(busy?'Уншиж байна…':register?'Бүртгүүлэх':'Нэвтрэх')),
    TextButton(onPressed:busy?null:()=>setState(()=>register=!register),child:Text(register?'Нэвтрэх':'Шинэ бүртгэл')),
  ]));
}

class AccountScreen extends StatefulWidget {
  final Api api;
  final String role;
  final void Function(Data) onAdd;
  const AccountScreen({super.key,required this.api,required this.role,required this.onAdd});
  @override State<AccountScreen> createState()=>_AccountScreenState();
}
class _AccountScreenState extends State<AccountScreen> {
  bool busy=false;
  List<dynamic> products=[],rooms=[],accounts=[],orders=[];
  String? error;
  @override void initState(){super.initState();reload();}
  Future<void> reload() async {
    if(mounted)setState(()=>busy=true);
    try{
      if(widget.role=='seller'){
        products=await widget.api.request('seller/products') as List;
        rooms=await widget.api.request('seller/live') as List;
      }else if(widget.role=='admin'){
        accounts=await widget.api.request('admin/accounts') as List;
        rooms=await widget.api.request('admin/live') as List;
      }else{orders=await widget.api.request('orders') as List;}
      if(mounted)setState(()=>error=null);
    }catch(_){if(mounted)setState(()=>error='Мэдээлэл авах боломжгүй');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> action(String path,Data data) async {
    if(busy)return;
    setState(()=>busy=true);
    try{await widget.api.request(path,body:data);await reload();}
    on ApiException catch (failure) {
      if (mounted) setState(() => error = failure.status == 503 && path.endsWith('/end')
          ? 'Дамжуулалтыг жагсаалтаас хаслаа. Холболтыг салгахын тулд дахин дуусгана уу.'
          : failure.status == 503 ? 'Дамжуулалтын сервертэй холбогдож чадсангүй.'
          : 'Үйлдэл амжилтгүй. Мэдээллээ шалгана уу.');
    } catch (_) { if (mounted) setState(() => error = 'Сүлжээгээ шалгана уу.'); }
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> create(bool product) async {
    String name = '', price = '', stock = '';
      final result=await showDialog<Data>(context:context,builder:(ctx)=>AlertDialog(title:Text(product?'Бараа нэмэх':'Шууд худалдаа эхлүүлэх'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(onChanged: (value) => name = value,decoration:const InputDecoration(labelText:'Нэр')),
        if(product)TextField(onChanged: (value) => price = value,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Үнэ (₮)')),
        if(product)TextField(onChanged: (value) => stock = value,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Үлдэгдэл')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Болих')),FilledButton(onPressed:()=>Navigator.pop(ctx,product?{'name':name,'price_mnt':int.tryParse(price),'stock':int.tryParse(stock)}:{'title':name}),child:const Text('Хадгалах'))]));
      if(result!=null&&mounted)await action(product?'seller/products':'seller/live',result);

  }
  Future<void> pin(dynamic room) async {
    final available=products.where((p)=>p['active']==true&&(p['stock'] as int)>0).toList();
    if(available.isEmpty){setState(()=>error='Үлдэгдэлтэй бараа алга.');return;}
    final id=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title:const Text('Бараа сонгох'),children:available.map((p)=>SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,p['id'].toString()),child:Text(p['name'].toString()))).toList()));
    if(id!=null&&mounted)await action('seller/live/'+room['id'].toString()+'/pin/'+id,{});
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.role=='seller'?'Худалдагч':widget.role=='admin'?'Удирдлага':'Миний захиалга'),actions:[
    IconButton(onPressed:busy?null:reload,icon:const Icon(Icons.refresh)),
    IconButton(tooltip:'Гарах', onPressed:busy?null:()=>Navigator.pop(context,true),icon:const Icon(Icons.logout_rounded)),
  ]),body:ListView(padding:const EdgeInsets.all(16),children:[
    if(busy)const LinearProgressIndicator(),
    if(error!=null)Text(error!),
    if(!busy && error==null && widget.role=='buyer' && orders.isEmpty)
      const _StatusPanel(icon: Icons.receipt_long_outlined, title:'Захиалга алга', description:'Таны захиалгууд энд харагдана.'),
    if(widget.role=='seller')...[
      FilledButton(onPressed:busy?null:()=>create(true),child:const Text('Бараа нэмэх')),
      FilledButton(onPressed:busy?null:()=>create(false),child:const Text('Шууд худалдаа үүсгэх')),
      ...products.map((p)=>ListTile(title:Text(p['name'].toString()),subtitle:Text(money(p['price_mnt'])+' · '+p['stock'].toString()))),
    ],
    if(widget.role=='admin')...accounts.map((a)=>ListTile(title:Text(a['email'].toString()),subtitle:Text(statusLabel(a['role'])),trailing:a['role']=='buyer'?TextButton(onPressed:busy?null:()=>action('admin/sellers/'+a['id'].toString()+'/approve',{}),child:const Text('Худалдагч болгох')):null)),
    ...rooms.map((r)=>Card(child:Column(children:[
      ListTile(title:Text(r['title'].toString()),subtitle:Text(statusLabel(r['status']))),
      if(r['status']=='live')Wrap(children:[
        if(widget.role=='seller')TextButton(onPressed:busy?null:()=>Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>LiveView(api:widget.api,id:r['id'].toString(),title:r['title'].toString(),onAdd:widget.onAdd))),child:const Text('Дамжуулах')),
        if(widget.role=='seller')TextButton(onPressed:busy?null:()=>pin(r),child:const Text('Бараа тогтоох')),
        TextButton(onPressed:busy?null:()=>action('live/'+r['id'].toString()+'/end',{}),child:const Text('Дуусгах')),
      ]),
    ]))),
    ...orders.map((o)=>ListTile(title:Text(money(o['total_mnt'])),subtitle:Text(statusLabel(o['status'])),trailing:o['status']=='pending_payment'?TextButton(onPressed:busy?null:()=>action('orders/'+o['id'].toString()+'/cancel',{}),child:const Text('Цуцлах')):null)),
  ]));
}

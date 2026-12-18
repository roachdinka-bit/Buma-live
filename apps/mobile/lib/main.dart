import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:uuid/uuid.dart';

void main() => runApp(const BumaApp());
const apiUrl = String.fromEnvironment('BUMA_API_URL', defaultValue: 'http://10.0.2.2:4000');
String money(Object? value) => '$value ₮';
typedef Data = Map<String,dynamic>;

class Api {
  String? token;
  String baseUrl=apiUrl;
  Future<dynamic> request(String path, {Data? body}) async {
    final uri = Uri.parse('$baseUrl/$path');
    final headers = {'Content-Type':'application/json', if(token != null) 'Authorization':'Bearer $token'};
    final res = await (body == null ? http.get(uri, headers: headers) : http.post(uri, headers:headers, body:jsonEncode(body))).timeout(const Duration(seconds:15));
    if(res.statusCode < 200 || res.statusCode >= 300) throw Exception('API status '+res.statusCode.toString());
    return jsonDecode(res.body);
  }
  Future<void> authenticate(String email,String password,bool register) async {
    final result = await request(register?'auth/register':'auth/login',body:{'email':email,'password':password});
    token = result['accessToken'] as String;
  }
}

class BumaApp extends StatelessWidget {
  const BumaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner:false, title:'BUMA LIVE',
    theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xffc51f43)),scaffoldBackgroundColor:const Color(0xfffaf9f8)),
    home:const Home(),
  );
}
class Home extends StatefulWidget {
  const Home({super.key});
  @override State<Home> createState()=>_HomeState();
}
class _HomeState extends State<Home> {
  final api=Api();
  final cart=<String,Data>{};
  String orderKey=const Uuid().v4();
  bool submitting=false;
  bool retryLocked=false;
  int page=0;
  late Future<dynamic> feed=api.request('live');
  void select(int index) => setState(() {page=index;if(index<2) feed=api.request(index==0?'live':'products');});
  void notice(String text) {if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  void add(Data item) {
    if(submitting||retryLocked) {notice('Өмнөх захиалгын төлөвийг шалгана уу');return;}
    final id=(item['product_id']??item['id']) as String;
    setState(() {
      final quantity=(cart[id]?['quantity'] as int? ?? 0)+1;
      if(quantity<=100 && quantity<=(item['stock'] as int? ?? 0)) {
        cart[id]={'product_id':id,'name':item['name'],'price_mnt':item['price_mnt'],'quantity':quantity};
        orderKey=const Uuid().v4();
      }
    });
    notice('Сагсыг шалгана уу');
  }
  Future<bool> signIn() async {
    if(api.token!=null) return true;
    final ok=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>Login(api:api)));
    if(mounted) setState((){});
    return ok==true;
  }
  Future<void> checkout() async {
    if(submitting||cart.isEmpty) return;
    setState(()=>submitting=true);
    try {
      if(!await signIn()||!mounted)return;
      final result=await api.request('orders',body:{'idempotency_key':orderKey,'items':cart.values.map((e)=>{'product_id':e['product_id'],'quantity':e['quantity']}).toList()});
      if(!mounted)return;
      setState(() {cart.clear();orderKey=const Uuid().v4();retryLocked=false;});
      notice('Захиалга бүртгэгдлээ. Төлбөр: '+money(result['total_mnt'])+'. Төлбөр хүлээгдэж байна.');
    } catch (_) {
      if(mounted)setState(()=>retryLocked=true);
      notice('Захиалгын төлөв тодорхойгүй. Ижил захиалгаар дахин оролдоно уу.');
    } finally {if(mounted)setState(()=>submitting=false);}
  }
  Future<void> configureServer() async {
    if(submitting||retryLocked){notice('Өмнөх захиалгыг шалгана уу');return;}
    final field=TextEditingController(text:api.baseUrl);
    String? chosen;
    try {
      chosen=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Серверийн тохиргоо'),
        content:Column(mainAxisSize:MainAxisSize.min,children:[
          const Text('HTTPS сервер ашиглана уу. Debug туршилтад итгэмжлэгдсэн дотоод сүлжээний HTTP хаяг ашиглаж болно. Бодит хэрэглэгчийн мэдээлэл бүү оруул.'),
          TextField(controller:field,keyboardType:TextInputType.url,autocorrect:false,decoration:const InputDecoration(labelText:'API URL')),
        ]),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Болих')),FilledButton(onPressed:()=>Navigator.pop(ctx,field.text.trim()),child:const Text('Холбох'))],
      ));
    }finally{field.dispose();}
    if(chosen==null||!mounted)return;
    final uri=Uri.tryParse(chosen);
    final host=uri?.host??'';
    final pieces=host.split('.').map(int.tryParse).toList();
    final local=host=='localhost'||(pieces.length==4&&pieces.every((n)=>n!=null&&n>=0&&n<=255)&&(pieces[0]==10||pieces[0]==127||(pieces[0]==192&&pieces[1]==168)||(pieces[0]==172&&pieces[1]!>=16&&pieces[1]!<=31)));
    if(uri==null||host.isEmpty||uri.userInfo.isNotEmpty||uri.hasQuery||uri.hasFragment||(uri.path.isNotEmpty&&uri.path!='/')||!(uri.scheme=='https'||(kDebugMode&&uri.scheme=='http'&&local))){
      notice('HTTPS эсвэл debug дотоод сүлжээний хаяг оруулна уу');return;
    }
    final candidate=chosen.replaceFirst(RegExp(r'/+
    if(!await signIn()||!mounted)return;
    try {
      final me=await api.request('me');
      if(!mounted)return;
      await Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>AccountScreen(api:api,role:me['role'].toString(),onAdd:add)));
    } catch(_){api.token=null;if(mounted){setState((){});notice('Дахин нэвтэрнэ үү');}}
  }
  Future<void> openLive(Data item) async {
    if(!await signIn()||!mounted)return;
    await Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>LiveView(api:api,id:item['id'] as String,title:item['title'].toString(),onAdd:add)));
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('BUMA LIVE',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:-0.8)),actions:[
      IconButton(onPressed:configureServer,tooltip:'Серверийн тохиргоо',icon:const Icon(Icons.settings_outlined)),
      IconButton(onPressed:openAccount,icon:Icon(api.token==null?Icons.person_outline:Icons.verified_user_outlined)),
      IconButton(onPressed:()=>select(page),icon:const Icon(Icons.refresh))]),
    body:SafeArea(child:page==2?cartView():Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.fromLTRB(20,12,20,16),child:Text(page==0?'Шууд худалдаа':'Бүтээгдэхүүн',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.bold))),
      Expanded(child:FutureBuilder<dynamic>(future:feed,builder:(context,snapshot){
        if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>select(page),child:const Text('Холболт амжилтгүй. Дахин оролдох')));
        final items=(snapshot.data as List? ?? []);
        if(items.isEmpty)return Center(child:Text(page==0?'Одоогоор шууд худалдаа байхгүй':'Одоогоор бүтээгдэхүүн байхгүй'));
        return ListView.builder(padding:const EdgeInsets.all(16),itemCount:items.length,itemBuilder:(context,i){
          final item=Map<String,dynamic>.from(items[i] as Map);
          return Card(child:ListTile(
            leading:CircleAvatar(child:Icon(page==0?Icons.live_tv:Icons.shopping_bag_outlined)),
            title:Text((page==0?item['title']:item['name']).toString()),
            subtitle:Text(page==0?'Шууд дамжуулалт':money(item['price_mnt'])),
            trailing:page==0?const Icon(Icons.play_arrow):IconButton(onPressed:()=>add(item),icon:const Icon(Icons.add_shopping_cart)),
            onTap:page==0?()=>openLive(item):null));
        });
      })),
    ])),
    bottomNavigationBar:NavigationBar(selectedIndex:page,onDestinationSelected:select,destinations:const [
      NavigationDestination(icon:Icon(Icons.live_tv),label:'Шууд'),
      NavigationDestination(icon:Icon(Icons.storefront_outlined),label:'Дэлгүүр'),
      NavigationDestination(icon:Icon(Icons.shopping_bag_outlined),label:'Сагс'),
    ]),
  );
  Widget cartView()=>Column(children:[
    Expanded(child:ListView(children:cart.values.map((item)=>ListTile(title:Text(item['name'].toString()),subtitle:Text(money(item['price_mnt'])+' × '+item['quantity'].toString()),trailing:IconButton(onPressed:submitting||retryLocked?null:()=>setState((){cart.remove(item['product_id']);orderKey=const Uuid().v4();}),icon:const Icon(Icons.delete_outline)))).toList())),
    Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      Text('Тооцоолсон дүн: '+money(cart.values.fold<int>(0,(sum,item)=>sum+(item['price_mnt'] as int)*(item['quantity'] as int)))),
      const Text('Эцсийн үнийг сервер баталгаажуулна. Онлайн төлбөр хараахан идэвхгүй.'),
      FilledButton(onPressed:submitting||cart.isEmpty?null:checkout,child:Text(submitting?'Уншиж байна…':retryLocked?'Дахин оролдох':'Захиалах')),
    ])),
  ]);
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

class LiveView extends StatefulWidget {
  final Api api;
  final String id,title;
  final void Function(Data) onAdd;
  const LiveView({super.key,required this.api,required this.id,required this.title,required this.onAdd});
  @override State<LiveView> createState()=>_LiveViewState();
}
class _LiveViewState extends State<LiveView>{
  final room=lk.Room();
  Data? details;
  final chatController=TextEditingController();
  List<dynamic> messages=[];
  Timer? poll;
  bool sending=false,refreshing=false;
  bool loading=true,host=false,broadcasting=false;
  String? error;
  @override void initState(){super.initState();room.addListener(changed);connect();poll=Timer.periodic(const Duration(seconds:3),(_)=>refreshLive());}
  void changed(){if(mounted)setState((){});}
  Future<void> connect() async {
    try{
      final result=await widget.api.request('live/'+widget.id+'/token',body:{});
      if(!mounted)return;
      host=result['host']==true;
      await room.connect(result['url'] as String,result['token'] as String);
      if(!mounted){await room.disconnect();return;}
      await refreshProduct();
    }catch(_){if(mounted)setState(()=>error='Шууд дамжуулалтад холбогдож чадсангүй.');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> refreshProduct() async {
    try{final result=await widget.api.request('live/'+widget.id);if(mounted)setState(()=>details=Map<String,dynamic>.from(result as Map));}
    catch(_){if(mounted)setState(()=>details=null);}
  }
  Future<void> refreshLive() async {
    if(refreshing||!mounted)return;
    refreshing=true;
    try{
      await refreshProduct();
      final data=await widget.api.request('live/'+widget.id+'/chat');
      if(mounted)setState(()=>messages=data as List);
    }catch(_){/* Retain last successful chat snapshot. */}
    finally{refreshing=false;}
  }
  Future<void> sendMessage() async {
    final message=chatController.text.trim();
    if(sending||message.isEmpty||message.length>500)return;
    setState(()=>sending=true);
    try{
      await widget.api.request('live/'+widget.id+'/chat',body:{'message':message});
      if(mounted){chatController.clear();await refreshLive();}
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Зурвас илгээж чадсангүй. Дахин оролдоно уу.')));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  Future<void> toggleBroadcast() async {
    try{
      final participant=room.localParticipant;
      if(participant==null)return;
      final next=!broadcasting;
      await participant.setCameraEnabled(next);
      try{await participant.setMicrophoneEnabled(next);}catch(_){await participant.setCameraEnabled(false);rethrow;}
      if(mounted)setState(()=>broadcasting=next);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Камер эсвэл микрофон ашиглах боломжгүй.')));}
  }
  lk.VideoTrack? get video {
    if(host){
      for(final publication in room.localParticipant?.videoTrackPublications ?? []){final track=publication.track;if(track is lk.VideoTrack)return track;}
    }
    for(final participant in room.remoteParticipants.values){
      for(final publication in participant.videoTrackPublications){final track=publication.track;if(track is lk.VideoTrack)return track;}
    }
    return null;
  }
  @override void dispose(){poll?.cancel();chatController.dispose();room.removeListener(changed);room.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final track=video,item=details;
    return Scaffold(appBar:AppBar(title:Text(widget.title),actions:[IconButton(onPressed:refreshProduct,icon:const Icon(Icons.refresh))]),body:Column(children:[
      Expanded(child:ColoredBox(color:Colors.black,child:Center(child:loading?const CircularProgressIndicator():track!=null?lk.VideoTrackRenderer(track):Text(error??'Дамжуулалт хүлээгдэж байна',style:const TextStyle(color:Colors.white))))),
      if(host&&!loading&&error==null)FilledButton(onPressed:toggleBroadcast,child:Text(broadcasting?'Камер унтраах':'Камер асаах')),
      if(item!=null&&item['product_id']!=null)ListTile(title:Text(item['name'].toString()),subtitle:Text(money(item['price_mnt'])),trailing:FilledButton(onPressed:()=>widget.onAdd(item),child:const Text('Сагсанд нэмэх'))),
      SizedBox(height:120,child:ListView.builder(reverse:true,itemCount:messages.length,itemBuilder:(context,i){final m=messages[messages.length-1-i];return Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Text(m['author'].toString()+': '+m['body'].toString()));})),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Row(children:[Expanded(child:TextField(controller:chatController,maxLength:500,decoration:const InputDecoration(hintText:'Зурвас бичих',counterText:''),onSubmitted:(_)=>sendMessage())),IconButton(onPressed:sending?null:sendMessage,icon:const Icon(Icons.send))]))),
    ]));
  }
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
    catch(_){if(mounted)setState(()=>error='Үйлдэл амжилтгүй. Дахин оролдоно уу.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> create(bool product) async {
    final name=TextEditingController(),price=TextEditingController(),stock=TextEditingController();
    try {
      final result=await showDialog<Data>(context:context,builder:(ctx)=>AlertDialog(title:Text(product?'Бараа нэмэх':'Шууд худалдаа эхлүүлэх'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Нэр')),
        if(product)TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Үнэ (₮)')),
        if(product)TextField(controller:stock,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Үлдэгдэл')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Болих')),FilledButton(onPressed:()=>Navigator.pop(ctx,product?{'name':name.text,'price_mnt':int.tryParse(price.text),'stock':int.tryParse(stock.text)}:{'title':name.text}),child:const Text('Хадгалах'))]));
      if(result!=null&&mounted)await action(product?'seller/products':'seller/live',result);
    }finally{name.dispose();price.dispose();stock.dispose();}
  }
  Future<void> pin(dynamic room) async {
    final available=products.where((p)=>p['active']==true&&(p['stock'] as int)>0).toList();
    final id=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title:const Text('Бараа сонгох'),children:available.map((p)=>SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,p['id'].toString()),child:Text(p['name'].toString()))).toList()));
    if(id!=null&&mounted)await action('seller/live/'+room['id'].toString()+'/pin/'+id,{});
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.role=='seller'?'Худалдагч':widget.role=='admin'?'Удирдлага':'Миний захиалга'),actions:[IconButton(onPressed:busy?null:reload,icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(16),children:[
    if(busy)const LinearProgressIndicator(),
    if(error!=null)Text(error!),
    if(widget.role=='seller')...[
      FilledButton(onPressed:busy?null:()=>create(true),child:const Text('Бараа нэмэх')),
      FilledButton(onPressed:busy?null:()=>create(false),child:const Text('Шууд худалдаа үүсгэх')),
      ...products.map((p)=>ListTile(title:Text(p['name'].toString()),subtitle:Text(money(p['price_mnt'])+' · '+p['stock'].toString()))),
    ],
    if(widget.role=='admin')...accounts.map((a)=>ListTile(title:Text(a['email'].toString()),subtitle:Text(a['role'].toString()),trailing:a['role']=='buyer'?TextButton(onPressed:busy?null:()=>action('admin/sellers/'+a['id'].toString()+'/approve',{}),child:const Text('Худалдагч болгох')):null)),
    ...rooms.map((r)=>Card(child:Column(children:[
      ListTile(title:Text(r['title'].toString()),subtitle:Text(r['status'].toString())),
      if(r['status']=='live')Wrap(children:[
        if(widget.role=='seller')TextButton(onPressed:busy?null:()=>Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>LiveView(api:widget.api,id:r['id'].toString(),title:r['title'].toString(),onAdd:widget.onAdd))),child:const Text('Дамжуулах')),
        if(widget.role=='seller')TextButton(onPressed:busy?null:()=>pin(r),child:const Text('Бараа тогтоох')),
        TextButton(onPressed:busy?null:()=>action('live/'+r['id'].toString()+'/end',{}),child:const Text('Дуусгах')),
      ]),
    ]))),
    ...orders.map((o)=>ListTile(title:Text(money(o['total_mnt'])),subtitle:Text(o['status'].toString()),trailing:o['status']=='pending_payment'?TextButton(onPressed:busy?null:()=>action('orders/'+o['id'].toString()+'/cancel',{}),child:const Text('Цуцлах')):null)),
  ]));
}
),'');
    try{
      final response=await http.get(Uri.parse(candidate+'/health')).timeout(const Duration(seconds:8));
      if(response.statusCode!=200||jsonDecode(response.body)['status']!='ok')throw Exception('Invalid health response');
      if(!mounted||submitting||retryLocked)return;
      setState((){api.baseUrl=candidate;api.token=null;cart.clear();orderKey=const Uuid().v4();page=0;feed=api.request('live');});
      notice('Сервер холбогдлоо. Дахин нэвтэрнэ үү.');
    }catch(_){notice('Серверт холбогдох боломжгүй');}
  }
  Future<void> openAccount() async {
    if(!await signIn()||!mounted)return;
    try {
      final me=await api.request('me');
      if(!mounted)return;
      await Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>AccountScreen(api:api,role:me['role'].toString(),onAdd:add)));
    } catch(_){api.token=null;if(mounted){setState((){});notice('Дахин нэвтэрнэ үү');}}
  }
  Future<void> openLive(Data item) async {
    if(!await signIn()||!mounted)return;
    await Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>LiveView(api:api,id:item['id'] as String,title:item['title'].toString(),onAdd:add)));
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('BUMA LIVE',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:-0.8)),actions:[
      IconButton(onPressed:openAccount,icon:Icon(api.token==null?Icons.person_outline:Icons.verified_user_outlined)),
      IconButton(onPressed:()=>select(page),icon:const Icon(Icons.refresh))]),
    body:SafeArea(child:page==2?cartView():Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.fromLTRB(20,12,20,16),child:Text(page==0?'Шууд худалдаа':'Бүтээгдэхүүн',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.bold))),
      Expanded(child:FutureBuilder<dynamic>(future:feed,builder:(context,snapshot){
        if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>select(page),child:const Text('Холболт амжилтгүй. Дахин оролдох')));
        final items=(snapshot.data as List? ?? []);
        if(items.isEmpty)return Center(child:Text(page==0?'Одоогоор шууд худалдаа байхгүй':'Одоогоор бүтээгдэхүүн байхгүй'));
        return ListView.builder(padding:const EdgeInsets.all(16),itemCount:items.length,itemBuilder:(context,i){
          final item=Map<String,dynamic>.from(items[i] as Map);
          return Card(child:ListTile(
            leading:CircleAvatar(child:Icon(page==0?Icons.live_tv:Icons.shopping_bag_outlined)),
            title:Text((page==0?item['title']:item['name']).toString()),
            subtitle:Text(page==0?'Шууд дамжуулалт':money(item['price_mnt'])),
            trailing:page==0?const Icon(Icons.play_arrow):IconButton(onPressed:()=>add(item),icon:const Icon(Icons.add_shopping_cart)),
            onTap:page==0?()=>openLive(item):null));
        });
      })),
    ])),
    bottomNavigationBar:NavigationBar(selectedIndex:page,onDestinationSelected:select,destinations:const [
      NavigationDestination(icon:Icon(Icons.live_tv),label:'Шууд'),
      NavigationDestination(icon:Icon(Icons.storefront_outlined),label:'Дэлгүүр'),
      NavigationDestination(icon:Icon(Icons.shopping_bag_outlined),label:'Сагс'),
    ]),
  );
  Widget cartView()=>Column(children:[
    Expanded(child:ListView(children:cart.values.map((item)=>ListTile(title:Text(item['name'].toString()),subtitle:Text(money(item['price_mnt'])+' × '+item['quantity'].toString()),trailing:IconButton(onPressed:submitting||retryLocked?null:()=>setState((){cart.remove(item['product_id']);orderKey=const Uuid().v4();}),icon:const Icon(Icons.delete_outline)))).toList())),
    Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      Text('Тооцоолсон дүн: '+money(cart.values.fold<int>(0,(sum,item)=>sum+(item['price_mnt'] as int)*(item['quantity'] as int)))),
      const Text('Эцсийн үнийг сервер баталгаажуулна. Онлайн төлбөр хараахан идэвхгүй.'),
      FilledButton(onPressed:submitting||cart.isEmpty?null:checkout,child:Text(submitting?'Уншиж байна…':retryLocked?'Дахин оролдох':'Захиалах')),
    ])),
  ]);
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

class LiveView extends StatefulWidget {
  final Api api;
  final String id,title;
  final void Function(Data) onAdd;
  const LiveView({super.key,required this.api,required this.id,required this.title,required this.onAdd});
  @override State<LiveView> createState()=>_LiveViewState();
}
class _LiveViewState extends State<LiveView>{
  final room=lk.Room();
  Data? details;
  final chatController=TextEditingController();
  List<dynamic> messages=[];
  Timer? poll;
  bool sending=false,refreshing=false;
  bool loading=true,host=false,broadcasting=false;
  String? error;
  @override void initState(){super.initState();room.addListener(changed);connect();poll=Timer.periodic(const Duration(seconds:3),(_)=>refreshLive());}
  void changed(){if(mounted)setState((){});}
  Future<void> connect() async {
    try{
      final result=await widget.api.request('live/'+widget.id+'/token',body:{});
      if(!mounted)return;
      host=result['host']==true;
      await room.connect(result['url'] as String,result['token'] as String);
      if(!mounted){await room.disconnect();return;}
      await refreshProduct();
    }catch(_){if(mounted)setState(()=>error='Шууд дамжуулалтад холбогдож чадсангүй.');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> refreshProduct() async {
    try{final result=await widget.api.request('live/'+widget.id);if(mounted)setState(()=>details=Map<String,dynamic>.from(result as Map));}
    catch(_){if(mounted)setState(()=>details=null);}
  }
  Future<void> refreshLive() async {
    if(refreshing||!mounted)return;
    refreshing=true;
    try{
      await refreshProduct();
      final data=await widget.api.request('live/'+widget.id+'/chat');
      if(mounted)setState(()=>messages=data as List);
    }catch(_){/* Retain last successful chat snapshot. */}
    finally{refreshing=false;}
  }
  Future<void> sendMessage() async {
    final message=chatController.text.trim();
    if(sending||message.isEmpty||message.length>500)return;
    setState(()=>sending=true);
    try{
      await widget.api.request('live/'+widget.id+'/chat',body:{'message':message});
      if(mounted){chatController.clear();await refreshLive();}
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Зурвас илгээж чадсангүй. Дахин оролдоно уу.')));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  Future<void> toggleBroadcast() async {
    try{
      final participant=room.localParticipant;
      if(participant==null)return;
      final next=!broadcasting;
      await participant.setCameraEnabled(next);
      try{await participant.setMicrophoneEnabled(next);}catch(_){await participant.setCameraEnabled(false);rethrow;}
      if(mounted)setState(()=>broadcasting=next);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Камер эсвэл микрофон ашиглах боломжгүй.')));}
  }
  lk.VideoTrack? get video {
    if(host){
      for(final publication in room.localParticipant?.videoTrackPublications ?? []){final track=publication.track;if(track is lk.VideoTrack)return track;}
    }
    for(final participant in room.remoteParticipants.values){
      for(final publication in participant.videoTrackPublications){final track=publication.track;if(track is lk.VideoTrack)return track;}
    }
    return null;
  }
  @override void dispose(){poll?.cancel();chatController.dispose();room.removeListener(changed);room.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final track=video,item=details;
    return Scaffold(appBar:AppBar(title:Text(widget.title),actions:[IconButton(onPressed:refreshProduct,icon:const Icon(Icons.refresh))]),body:Column(children:[
      Expanded(child:ColoredBox(color:Colors.black,child:Center(child:loading?const CircularProgressIndicator():track!=null?lk.VideoTrackRenderer(track):Text(error??'Дамжуулалт хүлээгдэж байна',style:const TextStyle(color:Colors.white))))),
      if(host&&!loading&&error==null)FilledButton(onPressed:toggleBroadcast,child:Text(broadcasting?'Камер унтраах':'Камер асаах')),
      if(item!=null&&item['product_id']!=null)ListTile(title:Text(item['name'].toString()),subtitle:Text(money(item['price_mnt'])),trailing:FilledButton(onPressed:()=>widget.onAdd(item),child:const Text('Сагсанд нэмэх'))),
      SizedBox(height:120,child:ListView.builder(reverse:true,itemCount:messages.length,itemBuilder:(context,i){final m=messages[messages.length-1-i];return Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Text(m['author'].toString()+': '+m['body'].toString()));})),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Row(children:[Expanded(child:TextField(controller:chatController,maxLength:500,decoration:const InputDecoration(hintText:'Зурвас бичих',counterText:''),onSubmitted:(_)=>sendMessage())),IconButton(onPressed:sending?null:sendMessage,icon:const Icon(Icons.send))]))),
    ]));
  }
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
    catch(_){if(mounted)setState(()=>error='Үйлдэл амжилтгүй. Дахин оролдоно уу.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> create(bool product) async {
    final name=TextEditingController(),price=TextEditingController(),stock=TextEditingController();
    try {
      final result=await showDialog<Data>(context:context,builder:(ctx)=>AlertDialog(title:Text(product?'Бараа нэмэх':'Шууд худалдаа эхлүүлэх'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Нэр')),
        if(product)TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Үнэ (₮)')),
        if(product)TextField(controller:stock,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Үлдэгдэл')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Болих')),FilledButton(onPressed:()=>Navigator.pop(ctx,product?{'name':name.text,'price_mnt':int.tryParse(price.text),'stock':int.tryParse(stock.text)}:{'title':name.text}),child:const Text('Хадгалах'))]));
      if(result!=null&&mounted)await action(product?'seller/products':'seller/live',result);
    }finally{name.dispose();price.dispose();stock.dispose();}
  }
  Future<void> pin(dynamic room) async {
    final available=products.where((p)=>p['active']==true&&(p['stock'] as int)>0).toList();
    final id=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title:const Text('Бараа сонгох'),children:available.map((p)=>SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,p['id'].toString()),child:Text(p['name'].toString()))).toList()));
    if(id!=null&&mounted)await action('seller/live/'+room['id'].toString()+'/pin/'+id,{});
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.role=='seller'?'Худалдагч':widget.role=='admin'?'Удирдлага':'Миний захиалга'),actions:[IconButton(onPressed:busy?null:reload,icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(16),children:[
    if(busy)const LinearProgressIndicator(),
    if(error!=null)Text(error!),
    if(widget.role=='seller')...[
      FilledButton(onPressed:busy?null:()=>create(true),child:const Text('Бараа нэмэх')),
      FilledButton(onPressed:busy?null:()=>create(false),child:const Text('Шууд худалдаа үүсгэх')),
      ...products.map((p)=>ListTile(title:Text(p['name'].toString()),subtitle:Text(money(p['price_mnt'])+' · '+p['stock'].toString()))),
    ],
    if(widget.role=='admin')...accounts.map((a)=>ListTile(title:Text(a['email'].toString()),subtitle:Text(a['role'].toString()),trailing:a['role']=='buyer'?TextButton(onPressed:busy?null:()=>action('admin/sellers/'+a['id'].toString()+'/approve',{}),child:const Text('Худалдагч болгох')):null)),
    ...rooms.map((r)=>Card(child:Column(children:[
      ListTile(title:Text(r['title'].toString()),subtitle:Text(r['status'].toString())),
      if(r['status']=='live')Wrap(children:[
        if(widget.role=='seller')TextButton(onPressed:busy?null:()=>Navigator.push<void>(context,MaterialPageRoute(builder:(_)=>LiveView(api:widget.api,id:r['id'].toString(),title:r['title'].toString(),onAdd:widget.onAdd))),child:const Text('Дамжуулах')),
        if(widget.role=='seller')TextButton(onPressed:busy?null:()=>pin(r),child:const Text('Бараа тогтоох')),
        TextButton(onPressed:busy?null:()=>action('live/'+r['id'].toString()+'/end',{}),child:const Text('Дуусгах')),
      ]),
    ]))),
    ...orders.map((o)=>ListTile(title:Text(money(o['total_mnt'])),subtitle:Text(o['status'].toString()),trailing:o['status']=='pending_payment'?TextButton(onPressed:busy?null:()=>action('orders/'+o['id'].toString()+'/cancel',{}),child:const Text('Цуцлах')):null)),
  ]));
}

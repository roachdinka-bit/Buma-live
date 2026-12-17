import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const BumaApp());
const apiUrl = String.fromEnvironment('BUMA_API_URL', defaultValue: 'http://10.0.2.2:4000');
String money(Object? value) => '$value ₮';

class BumaApp extends StatelessWidget {
  const BumaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'BUMA LIVE',
    theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xffc51f43)), scaffoldBackgroundColor: const Color(0xfffaf9f8)),
    home: const Home(),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}
class _HomeState extends State<Home> {
  int page = 0;
  late Future<List<Map<String,dynamic>>> feed = load('live');
  Future<List<Map<String,dynamic>>> load(String path) async {
    final response = await http.get(Uri.parse('$apiUrl/$path')).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw Exception('API error');
    return (jsonDecode(response.body) as List).map((e) => Map<String,dynamic>.from(e as Map)).toList();
  }
  void select(int index) {
    setState(() {
      page = index;
      feed = load(index == 0 ? 'live' : 'products');
    });
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('BUMA LIVE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.8)),
      actions: [IconButton(onPressed: () => select(page), icon: const Icon(Icons.refresh))],
    ),
    body: SafeArea(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(20,12,20,16), child: Text(page == 0 ? 'Шууд худалдаа' : 'Бүтээгдэхүүн', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold))),
      Expanded(child: FutureBuilder<List<Map<String,dynamic>>>(
        future: feed,
        builder: (context,snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Холболт амжилтгүй боллоо'),
            TextButton(onPressed: () => select(page),child: const Text('Дахин оролдох')),
          ]));
          final items = snapshot.data ?? [];
          if (items.isEmpty) return Center(child: Text(page == 0 ? 'Одоогоор шууд худалдаа байхгүй' : 'Одоогоор бүтээгдэхүүн байхгүй'));
          return ListView.separated(padding: const EdgeInsets.all(16),itemCount: items.length, separatorBuilder: (_,__) => const SizedBox(height: 10),
            itemBuilder: (context,i) {
              final item = items[i];
              return Card(child: ListTile(
                leading: CircleAvatar(child: Icon(page == 0 ? Icons.live_tv : Icons.shopping_bag_outlined)),
                title: Text((page == 0 ? item['title'] : item['name']).toString()),
                subtitle: Text(page == 0 ? 'Шууд дамжуулалт' : money(item['price_mnt'])),
              ));
            });
        },
      )),
    ])),
    bottomNavigationBar: NavigationBar(selectedIndex: page,onDestinationSelected: select,destinations: const [
      NavigationDestination(icon: Icon(Icons.live_tv),label:'Шууд'),
      NavigationDestination(icon: Icon(Icons.storefront_outlined),label:'Дэлгүүр'),
    ]),
  );
}

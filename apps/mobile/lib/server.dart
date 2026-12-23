part of 'main.dart';

const apiUrl = String.fromEnvironment('BUMA_API_URL');
const _serverKey = 'pilot.server';

// Accept a bare origin only. Never forward a previous session to a new origin.
String? serverOrigin(String input, {bool debug = kDebugMode}) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.path != '' && uri.path != '/') ||
      uri.port < 1 ||
      uri.port > 65535 ||
      uri.authority.contains('@')) {
    return null;
  }
  if (uri.scheme == 'https') return uri.origin;
  if (!debug || uri.scheme != 'http') return null;
  if (uri.host == 'localhost') return uri.origin;
  final parts = uri.host.split('.');
  if (parts.length != 4 ||
      !parts.every(
        (s) =>
            RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(s) && int.parse(s) <= 255,
      )) {
    return null;
  }
  final ip = parts.map(int.parse).toList();
  if (ip[0] == 127 ||
      ip[0] == 10 ||
      (ip[0] == 192 && ip[1] == 168) ||
      (ip[0] == 172 && ip[1] >= 16 && ip[1] <= 31)) {
    return uri.origin;
  }
  return null;
}

class _ServerDialog extends StatefulWidget {
  final String current;
  const _ServerDialog(this.current);

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late String draft = widget.current;
  bool busy = false;
  String? error;

  Future<void> verify() async {
    final candidate = serverOrigin(draft);
    if (candidate == null) {
      setState(() => error = 'Серверийн үндсэн HTTPS хаягийг оруулна уу.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final client = http.Client();
    try {
      Future<dynamic> read(String path) async {
        final request = http.Request('GET', Uri.parse('$candidate/$path'))
          ..followRedirects = false;
        final response = await http.Response.fromStream(
          await client.send(request),
        );
        if (response.statusCode != 200) throw const FormatException();
        return jsonDecode(utf8.decode(response.bodyBytes));
      }

      final health = await read('health').timeout(const Duration(seconds: 90));
      if (health['status'] != 'ok') throw const FormatException();
      final catalog = await Future.wait([
        read('products'),
        read('live'),
      ]).timeout(const Duration(seconds: 20));
      if (catalog.any((result) => result is! List))
        throw const FormatException();
      if (!mounted) return;
      await SharedPreferencesAsync().setString(_serverKey, candidate);
      if (mounted) Navigator.pop(context, candidate);
    } catch (_) {
      if (mounted)
        setState(() {
          error =
              'Сервертэй холбогдож чадсангүй. Хаягаа шалгаад дахин оролдоно уу.';
          busy = false;
        });
    } finally {
      client.close();
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Серверийн тохиргоо'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Зөвхөн итгэмжлэгдсэн серверийн HTTPS хаягийг оруулна уу. Сервер солиход сагс цэвэрлэгдэж, бүртгэлээс гарна.',
        ),
        if (kDebugMode)
          const Text('Туршилтын үед дотоод сүлжээний HTTP хаяг ашиглаж болно.'),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: draft,
          enabled: !busy,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Серверийн хаяг',
            hintText: 'https://…',
          ),
          onChanged: (value) => draft = value,
        ),
        if (busy) ...[
          const LinearProgressIndicator(),
          const Text('Шалгаж байна. Сервер асахад 90 секунд зарцуулж болно.'),
        ],
        if (error != null)
          Text(error!, style: const TextStyle(color: _BumaColor.red)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Болих'),
      ),
      FilledButton(
        onPressed: busy ? null : verify,
        child: const Text('Холбох'),
      ),
    ],
  );
}

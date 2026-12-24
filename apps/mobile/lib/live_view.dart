part of 'main.dart';

class LiveView extends StatefulWidget {
  final Api api;
  final String id, title;
  final void Function(Data) onAdd;
  const LiveView({
    super.key,
    required this.api,
    required this.id,
    required this.title,
    required this.onAdd,
  });
  @override
  State<LiveView> createState() => _LiveViewState();
}

class _LiveViewState extends State<LiveView> {
  lk.Room? room;
  Data? details;
  final chatController = TextEditingController();
  List<dynamic> messages = [];
  Timer? poll;
  bool sending = false, refreshing = false, changingMedia = false;
  bool loading = false, host = false, broadcasting = false, closed = false;
  String? error;

  String get path => 'live/${widget.id}';

  @override
  void initState() {
    super.initState();
    connect();
  }

  void changed() {
    if (mounted && !closed) setState(() {});
  }

  Future<void> leave() async {
    poll?.cancel();
    final current = room;
    room = null;
    if (current == null) return;
    current.removeListener(changed);
    try {
      await current.disconnect();
    } finally {
      await current.dispose();
    }
  }

  void stop(String reason) {
    if (!mounted || closed) return;
    setState(() {
      closed = true;
      error = reason;
      broadcasting = false;
      details = null;
      messages = [];
    });
    unawaited(leave());
  }

  bool handleFailure(Object failure) {
    if (failure is ApiException) {
      if (failure.status == 404) {
        stop('Шууд дамжуулалт дууслаа.');
        return true;
      }
      if (failure.status == 401 || failure.status == 403) {
        stop('Хандах эрх дууслаа. Дахин нэвтэрнэ үү.');
        return true;
      }
    }
    return false;
  }

  Future<void> connect() async {
    if (loading || closed) return;
    setState(() {
      loading = true;
      error = null;
      host = false;
      broadcasting = false;
    });
    try {
      await leave();
      if (!mounted) return;
      final result = await widget.api.request('$path/token', body: {});
      if (!mounted) return;
      host = result['host'] == true;
      final current = lk.Room();
      room = current;
      current.addListener(changed);
      await current.connect(result['url'] as String, result['token'] as String);
      if (!mounted || current != room) return;
      poll = Timer.periodic(const Duration(seconds: 3), (_) => refreshLive());
      unawaited(refreshLive());
    } catch (failure) {
      if (mounted && !handleFailure(failure)) {
        setState(() => error = 'Шууд дамжуулалтад холбогдож чадсангүй.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> refreshLive() async {
    if (refreshing || closed || !mounted) return;
    refreshing = true;
    try {
      final product = await widget.api.request(path);
      if (!mounted || closed) return;
      setState(() => details = Map<String, dynamic>.from(product as Map));
      final chat = await widget.api.request('$path/chat');
      if (mounted && !closed) setState(() => messages = chat as List);
    } catch (failure) {
      // Keep the last snapshot across transient network failures.
      handleFailure(failure);
    } finally {
      refreshing = false;
    }
  }

  Future<void> pin() async {
    try {
      final items = await widget.api.request('seller/products') as List;
      if (!mounted || closed) return;
      final choices = items.where((p) => p['active'] == true && p['stock'] > 0);
      if (choices.isEmpty) {
        notice('Үлдэгдэлтэй бараа алга.');
        return;
      }
      final id = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Бараа сонгох'),
          children: [
            for (final p in choices)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, p['id']),
                child: Text("${p['name']} · ${money(p['price_mnt'])}"),
              ),
          ],
        ),
      );
      if (id == null || !mounted || closed) return;
      await widget.api.request('seller/$path/pin/$id', body: {});
      await refreshLive();
    } catch (_) {
      notice('Барааг тогтоож чадсангүй. Үлдэгдлээ шалгана уу.');
    }
  }

  void notice(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> sendMessage() async {
    final message = chatController.text.trim();
    if (sending || closed || message.isEmpty || message.length > 500) return;
    setState(() => sending = true);
    try {
      await widget.api.request('$path/chat', body: {'message': message});
      if (!mounted) return;
      chatController.clear();
      await refreshLive();
    } catch (failure) {
      if (!handleFailure(failure))
        notice('Зурвас илгээж чадсангүй. Дахин оролдоно уу.');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> toggleBroadcast() async {
    final participant = room?.localParticipant;
    if (participant == null || changingMedia || !host || closed) return;
    setState(() => changingMedia = true);
    try {
      final next = !broadcasting;
      if (next) {
        final camera = await participant.setCameraEnabled(true);
        if (camera == null || !mounted || closed)
          throw StateError('Camera unavailable');
        final mic = await participant.setMicrophoneEnabled(true);
        if (mic == null) throw StateError('Microphone unavailable');
      } else {
        await Future.wait([
          participant.setCameraEnabled(false),
          participant.setMicrophoneEnabled(false),
        ]);
      }
      if (mounted && !closed) setState(() => broadcasting = next);
    } catch (_) {
      // Fail closed even if one device was already publishing.
      if (mounted && !closed) {
        setState(() {
          broadcasting = false;
          error = 'Камер, микрофоны зөвшөөрлөө шалгана уу.';
        });
        await leave();
      }
    } finally {
      if (mounted) setState(() => changingMedia = false);
    }
  }

  lk.VideoTrack? get video {
    if (host) {
      if (!broadcasting) return null;
      for (final publication
          in room?.localParticipant?.videoTrackPublications ?? []) {
        final track = publication.track;
        if (track is lk.VideoTrack && !publication.muted) return track;
      }
    } else if (room != null) {
      for (final participant in room!.remoteParticipants.values) {
        for (final publication in participant.videoTrackPublications) {
          final track = publication.track;
          if (track is lk.VideoTrack && !publication.muted) return track;
        }
      }
    }
    return null;
  }

  @override
  void dispose() {
    chatController.dispose();
    unawaited(leave());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final connected = room?.connectionState == lk.ConnectionState.connected;
    final reconnecting =
        room?.connectionState == lk.ConnectionState.reconnecting;
    final track = connected ? video : null, item = details;
    final retry =
        !closed && !loading && !reconnecting && (!connected || error != null);
    if (closed) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: _StatusPanel(
            icon: Icons.live_tv_outlined,
            title: error!,
            description: 'Бусад шууд худалдааг үзээрэй.',
            action: 'Буцах',
            onAction: () => Navigator.pop(context),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: _BumaColor.video,
      appBar: AppBar(
        backgroundColor: _BumaColor.video,
        foregroundColor: Colors.white,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            onPressed: connected ? refreshLive : null,
            tooltip: 'Бараа шинэчлэх',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, space) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ColoredBox(
                  color: _BumaColor.ink,
                  child: SizedBox(
                    height: (space.maxHeight * .62)
                        .clamp(180.0, 580.0)
                        .toDouble(),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (track != null)
                          lk.VideoTrackRenderer(track)
                        else ...[
                          const IgnorePointer(
                            child: CustomPaint(painter: _BroadcastLines()),
                          ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: loading || reconnecting
                                  ? const CircularProgressIndicator(
                                      color: _BumaColor.rose,
                                      semanticsLabel:
                                          'Шууд дамжуулалтад холбогдож байна',
                                    )
                                  : Text(
                                      error ??
                                          (connected
                                              ? 'Дамжуулалт хүлээгдэж байна'
                                              : 'Холболт тасарлаа'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                        if (track != null)
                          const Positioned(
                            top: 12,
                            left: 12,
                            child: _Pill(
                              label: 'ОДОО ШУУД',
                              live: true,
                              onDark: true,
                            ),
                          ),
                        if (track != null && messages.isNotEmpty)
                          Positioned(
                            left: 12,
                            right: 34,
                            bottom: 12,
                            child: _LiveChatBubble(
                              text:
                                  '${messages.last['author']}: ${messages.last['body']}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (retry)
                FilledButton.icon(
                  onPressed: connect,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Дахин холбогдох'),
                ),
              if (connected && !loading && error == null) ...[
                if (host) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: changingMedia ? null : toggleBroadcast,
                    icon: Icon(
                      broadcasting
                          ? Icons.videocam_off_outlined
                          : Icons.videocam_outlined,
                    ),
                    label: Text(
                      broadcasting
                          ? 'Камер, микрофон унтраах'
                          : 'Камер, микрофон асаах',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: pin,
                    icon: const Icon(Icons.push_pin_outlined),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    label: const Text('Бараа тогтоох'),
                  ),
                ],
                if (item != null && item['product_id'] != null) ...[
                  const SizedBox(height: 12),
                  _Surface(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Pill(label: 'ОНЦОЛСОН БАРАА'),
                          const SizedBox(height: 8),
                          Text(
                            item['name'].toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            money(item['price_mnt']),
                            style: const TextStyle(
                              color: _BumaColor.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (!host)
                            FilledButton(
                              onPressed: () => widget.onAdd(item),
                              child: const Text('Сагсанд нэмэх'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Шууд чат',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                if (messages.isEmpty)
                  const Text(
                    'Зурвас хараахан алга.',
                    style: TextStyle(color: Color(0xffbcc5dc)),
                  )
                else
                  _Surface(
                    child: SizedBox(
                      height: 128,
                      child: ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(10),
                        itemCount: messages.length,
                        itemBuilder: (context, i) {
                          final message = messages[messages.length - 1 - i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: message['author'].toString() + ': ',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  TextSpan(text: message['body'].toString()),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: chatController,
                        maxLength: 500,
                        decoration: const InputDecoration(
                          hintText: 'Зурвас бичих',
                          counterText: '',
                        ),
                        onSubmitted: (_) => sendMessage(),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      onPressed: sending ? null : sendMessage,
                      tooltip: 'Зурвас илгээх',
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

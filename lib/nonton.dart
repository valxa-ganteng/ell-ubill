import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layanan.dart';
import 'model.dart';
import 'pemutar.dart';
import 'suara.dart';
import 'tema.dart';

class NontonPage extends StatefulWidget {
  const NontonPage({super.key});

  @override
  State<NontonPage> createState() => _NontonPageState();
}

class _NontonPageState extends State<NontonPage> {
  final _service = RoomService();
  final _name = TextEditingController();
  final _code = TextEditingController();
  StreamSubscription<Uri>? _links;
  bool _busy = false;
  String? _lastCode;

  @override
  void initState() {
    super.initState();
    _load();
    _listenLinks();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _name.text = prefs.getString('nonton_nama') ?? '';
      _lastCode = prefs.getString('nonton_ruang');
    });
  }

  void _listenLinks() {
    if (kIsWeb) return;
    try {
      final links = AppLinks();
      links.getInitialLink().then((uri) {
        if (uri != null && mounted) _handleLink(uri);
      }).catchError((Object _) {});
      _links = links.uriLinkStream.listen(_handleLink, onError: (Object _) {});
    } catch (_) {}
  }

  void _handleLink(Uri uri) {
    if (uri.scheme != 'ellubill' || uri.host != 'room' || uri.pathSegments.isEmpty) return;
    final code = normalizeRoomCode(uri.pathSegments.first);
    if (!validRoomCode(code) || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _joinSheet(code);
    });
  }

  Future<void> _saveName() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('nonton_nama', _name.text.trim());
  }

  Future<void> _open(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('nonton_ruang', code);
    if (!mounted) return;
    setState(() => _lastCode = code);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RoomPage(code: code, service: _service),
    ));
  }

  Future<void> _create() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _saveName();
      final code = await _service.createRoom(_name.text);
      if (mounted) await _open(code);
    } catch (error) {
      if (mounted) _toast(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(String input) async {
    final code = normalizeRoomCode(input);
    if (!validRoomCode(code)) {
      _toast(context, 'Kode ruang tidak valid. Masukkan 10 karakter.');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _saveName();
      await _service.joinRoom(code, _name.text);
      if (mounted) await _open(code);
    } catch (error) {
      if (mounted) _toast(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _joinSheet([String? initial]) {
    _code.text = initial ?? '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: warnaPanel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Gabung ruang', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Minta kode atau tautan undangan dari pasanganmu.', style: TextStyle(color: warnaRedup)),
          const SizedBox(height: 18),
          TextField(
            controller: _code,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Kode ruang', hintText: 'ABCDE-FGHIJ'),
            onSubmitted: (_) async {
              Navigator.pop(sheetContext);
              await _join(_code.text);
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : () async {
                final code = _code.text;
                Navigator.pop(sheetContext);
                await _join(code);
              },
              icon: const Icon(Icons.login_rounded),
              label: const Text('Gabung'),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  void dispose() {
    _links?.cancel();
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF301024), warnaLatar, Color(0xFF101B32)],
              stops: [0, 0.52, 1],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Row(children: [
                      Expanded(child: FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: BrandMark())),
                      SizedBox(width: 8),
                      Pill(text: 'PRIVAT • 2 ORANG', icon: Icons.lock_outline_rounded),
                    ]),
                    const SizedBox(height: 64),
                    Center(
                      child: SizedBox(
                        width: 180,
                        height: 110,
                        child: Stack(alignment: Alignment.center, children: [
                          Positioned(left: 5, child: Avatar(name: _name.text.isEmpty ? 'E' : _name.text, size: 76)),
                          const Positioned(right: 5, child: Avatar(name: 'U', size: 76, blue: true)),
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              color: warnaPink,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: warnaPink.withValues(alpha: 0.45), blurRadius: 28)],
                            ),
                            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text('Nonton bareng,\ncuma kita.', textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 34, height: 1.08, fontWeight: FontWeight.w900, letterSpacing: -1)),
                    const SizedBox(height: 12),
                    const Text('Satu video. Satu ruang. Dua orang.', textAlign: TextAlign.center,
                        style: TextStyle(color: warnaRedup, fontSize: 15)),
                    const SizedBox(height: 34),
                    TextField(
                      controller: _name,
                      maxLength: 32,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Nama kamu', hintText: 'Biar pasangan tahu ini kamu', counterText: ''),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _busy ? null : _create,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: warnaPink),
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.add_rounded),
                      label: const Text('Buat ruang', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _joinSheet(),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), side: const BorderSide(color: warnaGaris)),
                      icon: const Icon(Icons.login_rounded),
                      label: const Text('Gabung dengan kode'),
                    ),
                    if (_lastCode != null && validRoomCode(_lastCode!)) ...[
                      const SizedBox(height: 14),
                      TextButton.icon(
                        onPressed: _busy ? null : () => _join(_lastCode!),
                        icon: const Icon(Icons.history_rounded, size: 18),
                        label: Text('Lanjutkan ruang $_lastCode'),
                      ),
                    ],
                    const SizedBox(height: 20),
                    const Text('Tidak ada ruang publik. Hanya orang dengan kode yang bisa bergabung.',
                        textAlign: TextAlign.center, style: TextStyle(color: warnaRedup, fontSize: 12)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class RoomPage extends StatefulWidget {
  const RoomPage({super.key, required this.code, required this.service});

  final String code;
  final RoomService service;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  final _playerKey = GlobalKey<SyncedPlayerState>();
  final _message = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  final Map<String, DateTime> _presence = {};
  StreamSubscription<RoomState?>? _roomSubscription;
  StreamSubscription<List<ChatMessage>>? _messageSubscription;
  StreamSubscription<Map<String, DateTime>>? _presenceSubscription;
  Timer? _heartbeat;
  Timer? _clock;
  late final VoiceChat _voice;
  RoomState? _room;
  String _uid = '';
  String? _error;
  bool _sending = false;
  bool _commandBusy = false;
  double? _seekPreview;
  double _lastDuration = 0;

  @override
  void initState() {
    super.initState();
    _uid = widget.service.uid ?? '';
    _voice = VoiceChat(service: widget.service, code: widget.code, uid: _uid);
    _roomSubscription = widget.service.watchRoom(widget.code).listen((room) {
      if (!mounted) return;
      if (room == null || room.closed || !room.members.containsKey(_uid)) {
        if (room?.closed == true) _toast(context, 'Ruang sudah ditutup.');
        Navigator.of(context).maybePop();
        return;
      }
      final previousVideo = _room?.video?.key;
      setState(() {
        _room = room;
        _error = null;
        if (previousVideo != room.video?.key) {
          _lastDuration = 0;
          _seekPreview = null;
        }
      });
      unawaited(_voice.setPartner(room.partnerOf(_uid)));
    }, onError: (Object error) {
      if (mounted) setState(() => _error = friendlyError(error));
    });
    _messageSubscription = widget.service.watchMessages(widget.code).listen((messages) {
      if (mounted) setState(() { _messages..clear()..addAll(messages); });
    }, onError: (Object error) {
      if (mounted) _toast(context, friendlyError(error));
    });
    _presenceSubscription = widget.service.watchPresence(widget.code).listen((presence) {
      if (mounted) setState(() { _presence..clear()..addAll(presence); });
    });
    _beat();
    _heartbeat = Timer.periodic(const Duration(seconds: 20), (_) => _beat());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _room?.playback.playing == true) setState(() {});
    });
  }

  void _beat() {
    unawaited(widget.service.heartbeat(widget.code).catchError((Object _) {}));
  }

  bool _online(String uid) {
    if (uid == _uid) return true;
    final at = _presence[uid];
    return at != null && DateTime.now().difference(at).inSeconds < 60;
  }

  Future<void> _pickVideo() async {
    final selected = await showModalBottomSheet<VideoItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: warnaPanel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const VideoPicker(),
    );
    if (selected == null || !mounted) return;
    try {
      await widget.service.setVideo(widget.code, selected);
      if (mounted) _toast(context, 'Video dibagikan ke ruang.');
    } catch (error) {
      if (mounted) _toast(context, friendlyError(error));
    }
  }

  Future<void> _toggle() async {
    final room = _room;
    if (room?.video == null) { _pickVideo(); return; }
    if (_commandBusy) return;
    setState(() => _commandBusy = true);
    try {
      final position = await _playerKey.currentState?.position() ?? room!.playback.positionAt(DateTime.now());
      await widget.service.setPlayback(widget.code, playing: !room!.playback.playing, position: position);
    } catch (error) {
      if (mounted) _toast(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _commandBusy = false);
    }
  }

  Future<void> _seek(double position) async {
    final room = _room;
    if (room == null) return;
    setState(() => _seekPreview = null);
    try {
      await widget.service.setPlayback(widget.code, playing: room.playback.playing, position: position);
    } catch (error) {
      if (mounted) _toast(context, friendlyError(error));
    }
  }

  void _duration(double duration) {
    if ((duration - _lastDuration).abs() < 1) return;
    _lastDuration = duration;
    if ((_room?.playback.duration ?? 0) - duration != 0) {
      unawaited(widget.service.setDuration(widget.code, duration).catchError((Object _) {}));
    }
  }

  void _ended() {
    final room = _room;
    if (room == null || room.hostId != _uid || !room.playback.playing) return;
    unawaited(widget.service.setPlayback(widget.code, playing: false, position: room.playback.duration).catchError((Object _) {}));
  }

  Future<void> _send([String? value]) async {
    final text = (value ?? _message.text).trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.service.sendMessage(widget.code, text);
      if (value == null && mounted) _message.clear();
    } catch (error) {
      if (mounted) _toast(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _share() async {
    try {
      await Share.share(invitationText(widget.code), subject: 'Undangan nonton berdua');
    } catch (_) {
      await _copy();
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: invitationText(widget.code)));
    if (mounted) _toast(context, 'Kode dan tautan undangan disalin.');
  }

  void _participants() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: warnaPanel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Peserta (${_room?.members.length ?? 1}/2)', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const Spacer(),
            const Pill(text: 'PRIVAT', icon: Icons.lock_outline_rounded),
          ]),
          const SizedBox(height: 16),
          for (final member in (_room?.members.values ?? const <RoomMember>[]))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Avatar(name: member.name, blue: member.uid != _uid),
              title: Text(member.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(member.uid == _room?.hostId ? 'Host' : 'Pasangan', style: const TextStyle(color: warnaRedup)),
              trailing: Pill(text: _online(member.uid) ? 'DARING' : 'OFFLINE', color: _online(member.uid) ? warnaHijau : warnaRedup),
            ),
          if (_room?.full != true)
            FilledButton.icon(onPressed: _share, icon: const Icon(Icons.person_add_alt_1_rounded), label: const Text('Undang pasangan')),
          if (_room?.full == true && _room?.hostId == _uid)
            TextButton.icon(
              onPressed: () async {
                final partner = _room?.partnerOf(_uid);
                if (partner == null) return;
                final ok = await _confirm('Lepas pasangan?', 'Slot akan kosong dan kamu bisa mengundang orang lain.');
                if (ok != true || !mounted) return;
                try { await widget.service.removePartner(widget.code, partner); } catch (error) { if (mounted) _toast(context, friendlyError(error)); }
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
              icon: const Icon(Icons.person_remove_outlined), label: const Text('Lepas pasangan'),
            ),
          const SizedBox(height: 8),
          ValueListenableBuilder<String>(valueListenable: _voice.status, builder: (_, status, __) => Text(status, style: const TextStyle(color: warnaRedup))),
          TextButton.icon(onPressed: _voice.retry, icon: const Icon(Icons.refresh_rounded), label: const Text('Coba sambungkan suara lagi')),
          const Divider(color: warnaGaris),
          Row(children: [
            Expanded(child: Text('Kode: ${widget.code}', style: const TextStyle(fontWeight: FontWeight.w700))),
            IconButton(onPressed: _copy, icon: const Icon(Icons.copy_rounded)),
            IconButton(onPressed: _share, icon: const Icon(Icons.share_rounded)),
          ]),
        ]),
      ),
    );
  }

  void _settings() {
    final name = TextEditingController(text: _room?.members[_uid]?.name ?? '');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: warnaPanel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Pengaturan ruang', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          TextField(controller: name, maxLength: 32, decoration: const InputDecoration(labelText: 'Nama kamu')),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () async {
              try {
                await widget.service.setName(widget.code, name.text);
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('nonton_nama', name.text.trim());
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              } catch (error) { if (mounted) _toast(context, friendlyError(error)); }
            },
            icon: const Icon(Icons.check_rounded), label: const Text('Simpan nama'),
          ),
          const SizedBox(height: 8),
          if (_room?.hostId == _uid)
            TextButton.icon(
              onPressed: () async {
                final ok = await _confirm('Tutup ruang?', 'Pasangan akan keluar dan kode ini tidak bisa dipakai lagi.');
                if (ok != true || !mounted) return;
                try { await widget.service.closeRoom(widget.code); } catch (error) { if (mounted) _toast(context, friendlyError(error)); }
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
              icon: const Icon(Icons.close_rounded, color: warnaPink), label: const Text('Tutup ruang', style: TextStyle(color: warnaPink)),
            ),
          TextButton.icon(onPressed: _leave, icon: const Icon(Icons.logout_rounded), label: const Text('Keluar ruang')),
        ]),
      ),
    ).whenComplete(name.dispose);
  }

  Future<bool?> _confirm(String title, String message) => showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: warnaPanel,
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lanjut')),
          ],
        ),
      );

  Future<void> _leave() async {
    final ok = await _confirm('Keluar ruang?', 'Ruang tetap tersimpan agar kalian bisa masuk lagi dengan kode yang sama.');
    if (ok == true && mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _emoji() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: warnaPanel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(20),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final emoji in ['❤️', '😂', '😍', '🔥', '👏'])
            IconButton(
              onPressed: () { Navigator.pop(sheetContext); _send(emoji); },
              icon: Text(emoji, style: const TextStyle(fontSize: 30)),
            ),
        ]),
      ),
    );
  }

  Widget _toolbar() => Row(children: [
        RoundButton(icon: Icons.close_rounded, onTap: _leave, tooltip: 'Keluar ruang'),
        const SizedBox(width: 6),
        RoundButton(icon: Icons.settings_outlined, onTap: _settings, tooltip: 'Pengaturan'),
        const Spacer(),
        const Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: BrandMark(small: true))),
        const Spacer(),
        RoundButton(icon: Icons.search_rounded, onTap: _pickVideo, tooltip: 'Pilih video'),
        const SizedBox(width: 6),
        Stack(clipBehavior: Clip.none, children: [
          RoundButton(icon: Icons.group_outlined, onTap: _participants, tooltip: 'Peserta'),
          Positioned(right: -1, top: -1, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(color: warnaPink, borderRadius: BorderRadius.circular(999)),
            child: Text('${_room?.members.length ?? 1}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
          )),
        ]),
      ]);

  Widget _empty() => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF2B1024), Color(0xFF111322), Color(0xFF0A0A0D)],
        )),
        child: Center(child: Padding(
          padding: const EdgeInsets.only(bottom: 220),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.play_circle_fill_rounded, color: warnaPink, size: 78),
            const SizedBox(height: 14),
            const Text('Pilih video untuk mulai', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('YouTube atau tautan video langsung', style: TextStyle(color: warnaRedup)),
            const SizedBox(height: 18),
            FilledButton.icon(onPressed: _pickVideo, icon: const Icon(Icons.add_rounded), label: const Text('Pilih video')),
          ]),
        )),
      );

  Widget _chat() {
    if (_messages.isEmpty) {
      return const Align(alignment: Alignment.bottomLeft, child: Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Text('Belum ada pesan. Sapa pasanganmu!', style: TextStyle(color: Colors.white70, fontSize: 13)),
      ));
    }
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.only(bottom: 8),
      itemCount: _messages.length,
      itemBuilder: (_, index) {
        final message = _messages[index];
        final own = message.senderId == _uid;
        final member = _room?.members[message.senderId];
        final name = member?.name ?? (own ? 'Aku' : 'Pasangan');
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(name: name, size: 30, blue: !own),
            const SizedBox(width: 8),
            Flexible(child: Container(
              padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
              decoration: BoxDecoration(
                color: own ? const Color(0xA6321230) : const Color(0xA615151D),
                borderRadius: const BorderRadius.only(topRight: Radius.circular(14), bottomLeft: Radius.circular(14), bottomRight: Radius.circular(14)),
                border: Border.all(color: own ? warnaPink.withValues(alpha: 0.28) : Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: TextStyle(color: own ? warnaPink : warnaBiru, fontSize: 11, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(message.text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.2)),
              ]),
            )),
          ]),
        );
      },
    );
  }

  Widget _nowPlaying(RoomState room) {
    final video = room.video!;
    final duration = room.playback.duration;
    final position = _seekPreview ?? room.playback.positionAt(DateTime.now());
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(color: const Color(0xB516161D), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withValues(alpha: 0.08))),
      child: Column(children: [
        Row(children: [
          if (video.thumbnail.isNotEmpty)
            ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(video.thumbnail, width: 42, height: 34, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.movie_rounded, color: warnaPink)))
          else
            const Icon(Icons.movie_rounded, color: warnaPink, size: 30),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('SEDANG DIPUTAR', style: TextStyle(color: warnaRedup, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.7)),
            Text(video.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          ])),
          IconButton(onPressed: _commandBusy ? null : _toggle, icon: Icon(room.playback.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white)),
        ]),
        if (duration > 0)
          Row(children: [
            Text(formatTime(position), style: const TextStyle(fontSize: 10, color: Colors.white70)),
            Expanded(child: SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), overlayShape: const RoundSliderOverlayShape(overlayRadius: 10)),
              child: Slider(
                value: position.clamp(0, duration).toDouble(), min: 0, max: duration,
                activeColor: warnaPink, inactiveColor: Colors.white24,
                onChanged: (value) => setState(() => _seekPreview = value), onChangeEnd: _seek,
              ),
            )),
            Text(formatTime(duration), style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ]),
      ]),
    );
  }

  Widget _input() => Row(children: [
        ValueListenableBuilder<bool>(valueListenable: _voice.micOn, builder: (_, on, __) => RoundButton(
          icon: on ? Icons.mic_rounded : Icons.mic_off_rounded,
          color: on ? warnaPink : Colors.black,
          background: Colors.white,
          onTap: () => unawaited(_voice.toggleMic()),
          tooltip: on ? 'Matikan mikrofon' : 'Nyalakan mikrofon',
        )),
        const SizedBox(width: 8),
        Expanded(child: TextField(
          controller: _message,
          maxLength: 500,
          textInputAction: TextInputAction.send,
          style: const TextStyle(color: Colors.white),
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
            hintText: 'Chat', counterText: '', isDense: true,
            filled: true, fillColor: const Color(0xA515151D),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: warnaPink)),
            suffixIcon: IconButton(onPressed: _sending ? null : () => _send(), icon: const Icon(Icons.send_rounded, color: warnaPink, size: 20)),
          ),
        )),
        IconButton(onPressed: _emoji, icon: const Icon(Icons.emoji_emotions_outlined, color: Colors.white)),
        IconButton(onPressed: _share, icon: const Icon(Icons.share_rounded, color: Colors.white)),
      ]);

  @override
  void dispose() {
    _roomSubscription?.cancel();
    _messageSubscription?.cancel();
    _presenceSubscription?.cancel();
    _heartbeat?.cancel();
    _clock?.cancel();
    _message.dispose();
    _scroll.dispose();
    unawaited(_voice.dispose());
    unawaited(widget.service.offline(widget.code).catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final height = MediaQuery.sizeOf(context).height;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: warnaLatar,
      body: Stack(fit: StackFit.expand, children: [
        if (room?.video != null)
          SyncedPlayer(key: _playerKey, video: room!.video!, playback: room.playback,
            onDuration: _duration, onEnded: _ended, onError: (message) => _toast(context, message))
        else
          _empty(),
        const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0x70000000), Color(0x00000000), Color(0x9A000000)], stops: [0, 0.4, 1],
        )))),
        Positioned(top: 0, left: 0, right: 0, child: SafeArea(bottom: false, child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: Column(children: [
            _toolbar(),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Pill(text: 'PRIVAT', icon: Icons.lock_outline_rounded),
              if (room?.full != true) ...[
                const SizedBox(width: 8),
                GestureDetector(onTap: _share, child: const Pill(text: 'UNDANG PASANGAN', icon: Icons.person_add_alt_1_rounded, color: Colors.white)),
              ],
            ]),
          ]),
        ))),
        if (room?.video != null && room?.playback.playing != true)
          Align(alignment: const Alignment(0, -0.18), child: RoundButton(icon: Icons.play_arrow_rounded, size: 72, onTap: _toggle,
            color: Colors.white, background: const Color(0x80FFFFFF))),
        Positioned(left: 12, right: 12, bottom: 0, child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (room?.video != null) ...[_nowPlaying(room!), const SizedBox(height: 8)],
          SizedBox(height: (height * 0.32).clamp(120, 270).toDouble(), child: _chat()),
          const SizedBox(height: 8),
          _input(),
          const SizedBox(height: 8),
        ]))),
        if (room == null)
          Center(child: _error == null
              ? const CircularProgressIndicator(color: warnaPink)
              : Padding(padding: const EdgeInsets.all(28), child: Text(_error!, textAlign: TextAlign.center))),
        ValueListenableBuilder<String?>(valueListenable: _voice.error, builder: (_, error, __) {
          if (error == null) return const SizedBox.shrink();
          return Positioned(top: 110, left: 18, right: 18, child: Material(
            color: const Color(0xD51B1B24), borderRadius: BorderRadius.circular(12),
            child: Padding(padding: const EdgeInsets.all(10), child: Text(error, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12))),
          ));
        }),
      ]),
    );
  }
}

class VideoPicker extends StatefulWidget {
  const VideoPicker({super.key});

  @override
  State<VideoPicker> createState() => _VideoPickerState();
}

class _VideoPickerState extends State<VideoPicker> {
  final _url = TextEditingController();
  final _title = TextEditingController();
  bool _direct = false;
  bool _busy = false;
  String? _error;

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && mounted) setState(() => _url.text = data!.text!);
  }

  Future<void> _submit() async {
    final parsed = parseVideoInput(_url.text, title: _title.text, direct: _direct);
    if (parsed == null) {
      setState(() => _error = _direct
          ? 'Masukkan tautan HTTPS video langsung yang bisa diakses publik.'
          : 'Masukkan tautan YouTube yang valid.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    var video = parsed;
    if (video.kind == VideoKind.youtube && _title.text.trim().isEmpty) {
      try {
        final response = await http.get(Uri.https('www.youtube.com', '/oembed', {
          'url': video.url, 'format': 'json',
        })).timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is Map && data['title'] is String) {
            video = VideoItem(kind: video.kind, id: video.id, title: data['title'] as String, url: video.url, thumbnail: video.thumbnail);
          }
        }
      } catch (_) {}
    }
    if (mounted) Navigator.pop(context, video);
  }

  @override
  void dispose() {
    _url.dispose();
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Pilih tontonan', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Video yang kamu pilih langsung muncul di ruang pasangan.', style: TextStyle(color: warnaRedup)),
          const SizedBox(height: 16),
          Row(children: [
            ChoiceChip(label: const Text('YouTube'), selected: !_direct, onSelected: (_) => setState(() { _direct = false; _error = null; }), selectedColor: warnaPink.withValues(alpha: 0.25)),
            const SizedBox(width: 8),
            ChoiceChip(label: const Text('MP4 / HLS'), selected: _direct, onSelected: (_) => setState(() { _direct = true; _error = null; }), selectedColor: warnaPink.withValues(alpha: 0.25)),
          ]),
          const SizedBox(height: 14),
          TextField(controller: _url, autofocus: true, decoration: InputDecoration(
            labelText: _direct ? 'Tautan video langsung HTTPS' : 'Tautan YouTube',
            hintText: _direct ? 'https://contoh.com/video.mp4' : 'https://youtube.com/watch?v=...',
            suffixIcon: IconButton(onPressed: _paste, icon: const Icon(Icons.content_paste_rounded)),
          )),
          const SizedBox(height: 10),
          TextField(controller: _title, maxLength: 100, decoration: const InputDecoration(labelText: 'Judul (opsional)', counterText: '')),
          if (_error != null) ...[const SizedBox(height: 8), Text(_error!, style: const TextStyle(color: warnaPink))],
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _busy ? null : _submit,
            icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.play_arrow_rounded),
            label: const Text('Tonton berdua'),
          )),
          const SizedBox(height: 8),
          const Text('Netflix, Disney+, dan Prime tidak diputar lewat tautan biasa. Gunakan YouTube atau video langsung yang bisa diputar publik.', style: TextStyle(color: warnaRedup, fontSize: 11)),
        ]),
      );
}

void _toast(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

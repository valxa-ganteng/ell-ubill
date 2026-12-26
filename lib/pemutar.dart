import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'model.dart';

class SyncedPlayer extends StatefulWidget {
  const SyncedPlayer({
    super.key,
    required this.video,
    required this.playback,
    this.onReady,
    this.onDuration,
    this.onEnded,
    this.onError,
  });

  final VideoItem video;
  final PlaybackState playback;
  final VoidCallback? onReady;
  final ValueChanged<double>? onDuration;
  final VoidCallback? onEnded;
  final ValueChanged<String>? onError;

  @override
  State<SyncedPlayer> createState() => SyncedPlayerState();
}

class SyncedPlayerState extends State<SyncedPlayer> {
  YoutubePlayerController? _youtube;
  StreamSubscription<YoutubePlayerValue>? _youtubeSubscription;
  VideoPlayerController? _direct;
  Timer? _timer;
  bool _ready = false;
  bool _ended = false;
  String? _error;
  double _duration = 0;
  String? _videoKey;

  @override
  void initState() {
    super.initState();
    _create();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _correctDrift());
  }

  @override
  void didUpdateWidget(covariant SyncedPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video.key != widget.video.key) {
      _disposePlayer();
      _create();
    } else if (oldWidget.playback.revision != widget.playback.revision) {
      _applyPlayback(forceSeek: true);
    }
  }

  void _create() {
    _videoKey = widget.video.key;
    _ready = false;
    _ended = false;
    _error = null;
    _duration = 0;
    if (widget.video.kind == VideoKind.youtube) {
      _youtube = YoutubePlayerController.fromVideoId(
        videoId: widget.video.id,
        autoPlay: false,
        params: const YoutubePlayerParams(
          showControls: false,
          showFullscreenButton: false,
          enableCaption: true,
          captionLanguage: 'id',
          interfaceLanguage: 'id',
          playsInline: true,
          pointerEvents: PointerEvents.none,
          origin: 'https://www.youtube.com',
        ),
      );
      _youtubeSubscription = _youtube!.listen((value) {
        if (!mounted || _videoKey != widget.video.key) return;
        if (value.hasError) {
          _setError('Video ini tidak bisa diputar di aplikasi. Coba video lain.');
          return;
        }
        final state = value.playerState;
        if (!_ready && state != PlayerState.unknown) {
          _ready = true;
          widget.onReady?.call();
          _applyPlayback(forceSeek: true);
        }
        if (state == PlayerState.ended && !_ended) {
          _ended = true;
          widget.onEnded?.call();
        }
        if (state == PlayerState.playing) _ended = false;
        if (value.metaData.duration.inSeconds > 0) {
          _reportDuration(value.metaData.duration.inSeconds.toDouble());
        }
        if (mounted) setState(() {});
      });
    } else {
      final controller = VideoPlayerController.networkUrl(Uri.parse(widget.video.url));
      _direct = controller;
      controller.addListener(_directListener);
      controller.initialize().then((_) {
        if (!mounted || _direct != controller) return;
        _ready = true;
        _reportDuration(controller.value.duration.inMilliseconds / 1000);
        widget.onReady?.call();
        _applyPlayback(forceSeek: true);
        if (mounted) setState(() {});
      }).catchError((Object _) {
        if (mounted && _direct == controller) {
          _setError('Tautan video tidak bisa diputar. Gunakan MP4 atau HLS yang bisa diakses publik.');
        }
      });
    }
  }

  void _directListener() {
    final controller = _direct;
    if (!mounted || controller == null) return;
    final value = controller.value;
    if (value.hasError) {
      _setError('Tautan video tidak bisa diputar. Coba tautan langsung lain.');
      return;
    }
    if (value.duration.inMilliseconds > 0) {
      _reportDuration(value.duration.inMilliseconds / 1000);
      if (value.position >= value.duration && !_ended) {
        _ended = true;
        widget.onEnded?.call();
      } else if (value.position < value.duration) {
        _ended = false;
      }
    }
  }

  void _reportDuration(double value) {
    if (value.isFinite && value > 0 && (value - _duration).abs() > 0.5) {
      _duration = value;
      widget.onDuration?.call(value);
    }
  }

  void _setError(String text) {
    if (!mounted || _error == text) return;
    setState(() => _error = text);
    widget.onError?.call(text);
  }

  Future<double> position() async {
    try {
      if (_youtube != null && _ready) return await _youtube!.currentTime;
      if (_direct != null && _direct!.value.isInitialized) {
        return _direct!.value.position.inMilliseconds / 1000;
      }
    } catch (_) {}
    return widget.playback.positionAt(DateTime.now());
  }

  Future<void> _applyPlayback({bool forceSeek = false}) async {
    if (!_ready || _error != null) return;
    final playback = widget.playback;
    final target = playback.positionAt(DateTime.now());
    try {
      if (_youtube != null) {
        final current = await _youtube!.currentTime;
        if (forceSeek || (current - target).abs() > 2.5) {
          await _youtube!.seekTo(seconds: target, allowSeekAhead: true);
        }
        if (playback.playing) {
          await _youtube!.playVideo();
        } else {
          await _youtube!.pauseVideo();
        }
        final duration = await _youtube!.duration;
        _reportDuration(duration);
      } else if (_direct != null && _direct!.value.isInitialized) {
        final controller = _direct!;
        final current = controller.value.position.inMilliseconds / 1000;
        if (forceSeek || (current - target).abs() > 2.5) {
          await controller.seekTo(Duration(milliseconds: (target * 1000).round()));
        }
        if (playback.playing) {
          await controller.play();
        } else {
          await controller.pause();
        }
      }
    } catch (_) {}
  }

  Future<void> _correctDrift() async {
    if (!_ready || !widget.playback.playing || _error != null) return;
    final current = await position();
    final target = widget.playback.positionAt(DateTime.now());
    if ((current - target).abs() > 2.5) {
      await _applyPlayback(forceSeek: true);
    }
    if (_youtube != null && _duration == 0) {
      try {
        _reportDuration(await _youtube!.duration);
      } catch (_) {}
    }
  }

  void _disposePlayer() {
    _youtubeSubscription?.cancel();
    _youtubeSubscription = null;
    _youtube?.close();
    _youtube = null;
    final direct = _direct;
    _direct = null;
    direct?.removeListener(_directListener);
    direct?.dispose();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _disposePlayer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (size.height <= 0 || size.width <= 0) return const SizedBox.shrink();
      Widget player;
      if (_youtube != null) {
        final width = size.width / size.height > 16 / 9
            ? size.width
            : size.height * 16 / 9;
        final height = width * 9 / 16;
        player = Stack(children: [
          Positioned(
            left: (size.width - width) / 2,
            top: (size.height - height) / 2,
            width: width,
            height: height,
            child: IgnorePointer(
              child: YoutubePlayer(
                controller: _youtube!,
                aspectRatio: 16 / 9,
                backgroundColor: Colors.black,
                enableFullScreenOnVerticalDrag: false,
              ),
            ),
          ),
        ]);
      } else if (_direct != null && _direct!.value.isInitialized) {
        final value = _direct!.value;
        player = FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: value.size.width,
            height: value.size.height,
            child: VideoPlayer(_direct!),
          ),
        );
      } else {
        player = const SizedBox.expand();
      }
      return ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: Colors.black, child: player),
          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.white, size: 42),
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 15)),
                ]),
              ),
            )
          else if (!_ready)
            const Center(child: CircularProgressIndicator(color: Color(0xFFFF2D78))),
        ]),
      );
    });
  }
}

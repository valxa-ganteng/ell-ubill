import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'layanan.dart';
import 'model.dart';

class VoiceChat {
  VoiceChat({required this.service, required this.code, required this.uid});

  final RoomService service;
  final String code;
  final String uid;
  final ValueNotifier<bool> micOn = ValueNotifier(false);
  final ValueNotifier<String> status = ValueNotifier('Menunggu pasangan');
  final ValueNotifier<String?> error = ValueNotifier(null);

  RTCPeerConnection? _peer;
  RTCRtpTransceiver? _audio;
  RTCVideoRenderer? _remoteRenderer;
  MediaStream? _microphone;
  MediaStream? _outgoingStream;
  StreamSubscription<Map<String, dynamic>?>? _signalSubscription;
  String? _partner;
  String _session = newRoomCode();
  String? _remoteSession;
  String? _lastOffer;
  String? _lastAnswer;
  bool _remoteDescriptionSet = false;
  bool _disposed = false;
  int _generation = 0;
  final Set<String> _seenCandidates = {};
  final List<Map<String, dynamic>> _pendingCandidates = [];

  bool get _offerer => _partner != null && uid.compareTo(_partner!) < 0;

  Future<void> setPartner(String? partner) async {
    if (_partner == partner) return;
    _partner = partner;
    final generation = ++_generation;
    await _reset();
    if (_disposed || generation != _generation || partner == null) return;
    await _start(partner, generation);
  }

  Future<void> retry() async {
    final partner = _partner;
    if (partner == null) return;
    final generation = ++_generation;
    await _reset();
    if (!_disposed && generation == _generation) {
      await _start(partner, generation);
    }
  }

  Future<void> _start(String partner, int generation) async {
    status.value = 'Menghubungkan suara';
    error.value = null;
    _session = newRoomCode();
    try {
      _peer = await createPeerConnection({
        'iceServers': _iceServers(),
        'sdpSemantics': 'unified-plan',
      });
      if (_disposed || generation != _generation) return;
      _outgoingStream = await createLocalMediaStream('ellubill-$uid');
      _audio = await _peer!.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
        init: RTCRtpTransceiverInit(
          direction: TransceiverDirection.SendRecv,
          streams: [_outgoingStream!],
        ),
      );
      _peer!.onIceCandidate = (candidate) {
        final value = candidate.candidate;
        if (_disposed || value == null || value.isEmpty) return;
        unawaited(service.addCandidate(code, {
          'candidate': value,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
          'session': _session,
        }).catchError((Object _) {}));
      };
      _peer!.onConnectionState = (state) {
        if (_disposed) return;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          status.value = 'Suara terhubung';
          error.value = null;
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          status.value = 'Suara belum terhubung';
          error.value = 'Suara belum terhubung. Coba lagi atau cek jaringan.';
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          status.value = 'Suara terputus';
        }
      };
      _peer!.onTrack = (event) async {
        if (_disposed || event.streams.isEmpty) return;
        try {
          _remoteRenderer ??= RTCVideoRenderer();
          await _remoteRenderer!.initialize();
          _remoteRenderer!.srcObject = event.streams.first;
        } catch (_) {}
      };
      _signalSubscription = service.watchSignal(code, partner).listen(
        (data) {
          if (data != null) unawaited(_handleSignal(data));
        },
        onError: (Object e) {
          if (!_disposed) error.value = friendlyError(e);
        },
      );
      try {
        await Helper.setSpeakerphoneOn(true);
      } catch (_) {}
      if (_offerer) await _publishOffer();
    } catch (_) {
      if (!_disposed) {
        status.value = 'Suara belum terhubung';
        error.value = 'Suara belum bisa dimulai. Coba lagi.';
      }
    }
  }

  Future<void> _publishOffer() async {
    final peer = _peer;
    if (peer == null || _disposed) return;
    final offer = await peer.createOffer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': 0,
    });
    await service.writeSignal(code, {
      'session': _session,
      'offer': {'sdp': offer.sdp, 'type': offer.type},
      'answer': null,
      'forSession': null,
      'candidates': <Map<String, dynamic>>[],
    });
    await peer.setLocalDescription(offer);
  }

  Future<void> _handleSignal(Map<String, dynamic> data) async {
    final peer = _peer;
    if (peer == null || _disposed) return;
    try {
      final remoteSession = (data['session'] ?? '').toString();
      if (remoteSession.isNotEmpty && remoteSession != _remoteSession) {
        _remoteSession = remoteSession;
        _seenCandidates.clear();
        _pendingCandidates.clear();
        _lastAnswer = null;
      }
      final offer = data['offer'];
      if (!_offerer && offer is Map && offer['sdp'] is String) {
        final session = (data['session'] ?? '').toString();
        final key = '$session:${offer['sdp']}';
        if (key != _lastOffer) {
          _lastOffer = key;
          _remoteDescriptionSet = false;
          await peer.setRemoteDescription(
            RTCSessionDescription(offer['sdp'] as String, 'offer'),
          );
          _remoteDescriptionSet = true;
          final answer = await peer.createAnswer({
            'offerToReceiveAudio': 1,
            'offerToReceiveVideo': 0,
          });
          await service.writeSignal(code, {
            'session': _session,
            'forSession': session,
            'answer': {'sdp': answer.sdp, 'type': answer.type},
            'offer': null,
            'candidates': <Map<String, dynamic>>[],
          });
          await peer.setLocalDescription(answer);
          await _flushCandidates();
        }
      }
      final answer = data['answer'];
      if (_offerer &&
          data['forSession'] == _session &&
          answer is Map &&
          answer['sdp'] is String) {
        final sdp = answer['sdp'] as String;
        if (_lastAnswer != sdp) {
          _lastAnswer = sdp;
          await peer.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));
          _remoteDescriptionSet = true;
          await _flushCandidates();
        }
      }
      final candidates = data['candidates'];
      if (candidates is List) {
        for (final candidate in candidates.whereType<Map>()) {
          final value = Map<String, dynamic>.from(candidate);
          final key = '${value['sdpMid']}:${value['sdpMLineIndex']}:${value['candidate']}';
          if (_seenCandidates.contains(key) || value['candidate'] is! String) continue;
          _seenCandidates.add(key);
          if (_remoteDescriptionSet) {
            await _addCandidate(value);
          } else {
            _pendingCandidates.add(value);
          }
        }
      }
    } catch (_) {
      if (!_disposed) error.value = 'Sinyal suara belum tersambung. Coba lagi.';
    }
  }

  Future<void> _flushCandidates() async {
    final pending = List<Map<String, dynamic>>.from(_pendingCandidates);
    _pendingCandidates.clear();
    for (final candidate in pending) {
      await _addCandidate(candidate);
    }
  }

  Future<void> _addCandidate(Map<String, dynamic> data) async {
    final peer = _peer;
    if (peer == null) return;
    try {
      await peer.addCandidate(RTCIceCandidate(
        data['candidate'] as String,
        data['sdpMid']?.toString(),
        (data['sdpMLineIndex'] as num?)?.toInt(),
      ));
    } catch (_) {}
  }

  Future<void> toggleMic() async {
    if (_partner == null) {
      error.value = 'Undang pasangan dulu untuk mengaktifkan suara.';
      return;
    }
    if (micOn.value) {
      await _stopMicrophone();
      return;
    }
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      if (_disposed) {
        await stream.dispose();
        return;
      }
      _microphone = stream;
      final track = stream.getAudioTracks().isNotEmpty
          ? stream.getAudioTracks().first
          : null;
      if (track == null) throw StateError('No audio track');
      await _outgoingStream?.addTrack(track);
      if (_audio != null) await _audio!.sender.replaceTrack(track);
      track.enabled = true;
      micOn.value = true;
      error.value = null;
    } catch (_) {
      error.value = 'Izin mikrofon ditolak atau tidak tersedia.';
      micOn.value = false;
    }
  }

  Future<void> _stopMicrophone() async {
    final stream = _microphone;
    _microphone = null;
    if (_audio != null) {
      try {
        await _audio!.sender.replaceTrack(null);
      } catch (_) {}
    }
    if (stream != null) {
      for (final track in stream.getTracks()) {
        track.enabled = false;
        await _outgoingStream?.removeTrack(track);
        await track.stop();
      }
      await stream.dispose();
    }
    micOn.value = false;
  }

  Future<void> _reset() async {
    await _signalSubscription?.cancel();
    _signalSubscription = null;
    await _stopMicrophone();
    final peer = _peer;
    _peer = null;
    _audio = null;
    _lastOffer = null;
    _lastAnswer = null;
    _remoteSession = null;
    _remoteDescriptionSet = false;
    _seenCandidates.clear();
    _pendingCandidates.clear();
    if (peer != null) await peer.close();
    final outgoing = _outgoingStream;
    _outgoingStream = null;
    if (outgoing != null) await outgoing.dispose();
    final renderer = _remoteRenderer;
    _remoteRenderer = null;
    if (renderer != null) await renderer.dispose();
    if (_partner == null) status.value = 'Menunggu pasangan';
  }

  Future<void> dispose() async {
    _disposed = true;
    _generation++;
    await _reset();
    await service.clearSignal(code).catchError((Object _) {});
    micOn.dispose();
    status.dispose();
    error.dispose();
  }

  List<Map<String, dynamic>> _iceServers() {
    final servers = <Map<String, dynamic>>[
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ];
    const turn = String.fromEnvironment('TURN_URL');
    const user = String.fromEnvironment('TURN_USERNAME');
    const credential = String.fromEnvironment('TURN_PASSWORD');
    if (turn.isNotEmpty) {
      servers.add({
        'urls': turn.split(',').map((url) => url.trim()).where((url) => url.isNotEmpty).toList(),
        if (user.isNotEmpty) 'username': user,
        if (credential.isNotEmpty) 'credential': credential,
      });
    }
    return servers;
  }
}

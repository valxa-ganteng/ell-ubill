import 'dart:math';

const roomCodeLength = 10;
const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String newRoomCode() {
  final random = Random.secure();
  return List.generate(
    roomCodeLength,
    (_) => _alphabet[random.nextInt(_alphabet.length)],
  ).join();
}

String normalizeRoomCode(String input) {
  final text = input.trim();
  final link = RegExp(r'ellubill://room/([A-Za-z0-9-]+)', caseSensitive: false)
      .firstMatch(text);
  final embedded = RegExp(r'\b([A-HJ-NP-Z2-9]{5}[- ]?[A-HJ-NP-Z2-9]{5})\b', caseSensitive: false).firstMatch(text);
  final raw = link?.group(1) ?? embedded?.group(1) ?? text;
  return raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
}

bool validRoomCode(String code) =>
    RegExp('^[$_alphabet]{$roomCodeLength}\$').hasMatch(code);

String roomLink(String code) => 'ellubill://room/$code';

String invitationText(String code) =>
    'Nonton bareng aku di Ell & Ubill? Ruang ini privat untuk dua orang.\n'
    'Kode: $code\n${roomLink(code)}\n'
    'Kalau tautan tidak terbuka, buka aplikasi dan pilih Gabung, lalu masukkan kodenya.';

enum VideoKind { youtube, direct }

class VideoItem {
  const VideoItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.url,
    this.thumbnail = '',
  });

  final VideoKind kind;
  final String id;
  final String title;
  final String url;
  final String thumbnail;

  String get key => '${kind.name}:$id';

  Map<String, dynamic> toMap() => {
        'kind': kind.name,
        'id': id,
        'title': title,
        'url': url,
        'thumbnail': thumbnail,
      };

  factory VideoItem.fromMap(Map<String, dynamic> data) => VideoItem(
        kind: data['kind'] == 'direct' ? VideoKind.direct : VideoKind.youtube,
        id: (data['id'] ?? '').toString(),
        title: (data['title'] ?? '').toString(),
        url: (data['url'] ?? '').toString(),
        thumbnail: (data['thumbnail'] ?? '').toString(),
      );
}

String? youtubeId(String input) {
  final text = input.trim();
  if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(text)) return text;
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null) return null;
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  String? candidate;
  if (host == 'youtu.be' && uri.pathSegments.isNotEmpty) {
    candidate = uri.pathSegments.first;
  } else if (host == 'youtube.com' ||
      host == 'm.youtube.com' ||
      host == 'music.youtube.com' ||
      host == 'youtube-nocookie.com') {
    candidate = uri.queryParameters['v'];
    if (candidate == null && uri.pathSegments.length >= 2) {
      final prefix = uri.pathSegments.first;
      if (const {'shorts', 'live', 'embed', 'v'}.contains(prefix)) {
        candidate = uri.pathSegments[1];
      }
    }
  }
  if (candidate == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(candidate)) {
    return null;
  }
  return candidate;
}

VideoItem? parseVideoInput(String input, {String? title, bool direct = false}) {
  final text = input.trim();
  if (text.isEmpty) return null;
  final id = youtubeId(text);
  if (id != null) {
    return VideoItem(
      kind: VideoKind.youtube,
      id: id,
      title: title?.trim().isNotEmpty == true ? title!.trim() : 'Video YouTube',
      url: 'https://www.youtube.com/watch?v=$id',
      thumbnail: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
    );
  }
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null || uri.host.isEmpty || uri.scheme != 'https') return null;
  if (!direct &&
      !RegExp(r'\.(mp4|m3u8|webm|mov|m4v)$', caseSensitive: false)
          .hasMatch(uri.path)) {
    return null;
  }
  if (RegExp(r'youtube\.com$|youtu\.be$', caseSensitive: false)
      .hasMatch(uri.host)) {
    return null;
  }
  final filename = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
  final fallback = filename.isNotEmpty
      ? Uri.decodeComponent(filename).replaceAll(RegExp(r'[_-]'), ' ')
      : uri.host;
  return VideoItem(
    kind: VideoKind.direct,
    id: uri.toString(),
    title: title?.trim().isNotEmpty == true ? title!.trim() : fallback,
    url: uri.toString(),
  );
}

class PlaybackState {
  const PlaybackState({
    this.playing = false,
    this.position = 0,
    this.duration = 0,
    this.revision = 0,
    this.updatedAt,
  });

  final bool playing;
  final double position;
  final double duration;
  final int revision;
  final DateTime? updatedAt;

  double positionAt(DateTime now) {
    final elapsed = playing && updatedAt != null
        ? now.difference(updatedAt!).inMilliseconds / 1000
        : 0.0;
    final value = position + (elapsed < 0 ? 0 : elapsed);
    if (duration > 0 && value > duration) return duration;
    return value < 0 ? 0 : value;
  }

  factory PlaybackState.fromMap(Map<String, dynamic> data) => PlaybackState(
        playing: data['playing'] == true,
        position: (data['position'] as num?)?.toDouble() ?? 0,
        duration: (data['duration'] as num?)?.toDouble() ?? 0,
        revision: (data['revision'] as num?)?.toInt() ?? 0,
        updatedAt: data['updatedAt'] is DateTime
            ? data['updatedAt'] as DateTime
            : null,
      );
}

class RoomMember {
  const RoomMember({required this.uid, required this.name});

  final String uid;
  final String name;
}

class RoomState {
  const RoomState({
    required this.code,
    required this.hostId,
    required this.members,
    this.video,
    this.playback = const PlaybackState(),
    this.closed = false,
  });

  final String code;
  final String hostId;
  final Map<String, RoomMember> members;
  final VideoItem? video;
  final PlaybackState playback;
  final bool closed;

  bool get full => members.length >= 2;

  String? partnerOf(String uid) {
    for (final member in members.keys) {
      if (member != uid) return member;
    }
    return null;
  }

  bool canJoin(String uid) =>
      !closed && (members.containsKey(uid) || members.length < 2);

  factory RoomState.fromMap(String code, Map<String, dynamic> data) {
    final members = <String, RoomMember>{};
    final rawMembers = data['members'];
    if (rawMembers is Map) {
      for (final entry in rawMembers.entries) {
        final value = entry.value;
        if (value is Map) {
          members[entry.key.toString()] = RoomMember(
            uid: entry.key.toString(),
            name: (value['name'] ?? 'Pasangan').toString(),
          );
        }
      }
    }
    final video = data['video'];
    final playback = data['playback'];
    return RoomState(
      code: code,
      hostId: (data['hostId'] ?? '').toString(),
      members: members,
      video: video is Map
          ? VideoItem.fromMap(Map<String, dynamic>.from(video))
          : null,
      playback: playback is Map
          ? PlaybackState.fromMap(Map<String, dynamic>.from(playback))
          : const PlaybackState(),
      closed: data['closed'] == true,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime createdAt;
}

String formatTime(double seconds) {
  final total = seconds.isFinite ? seconds.round().clamp(0, 864000) : 0;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final rest = total % 60;
  String two(int value) => value.toString().padLeft(2, '0');
  return hours > 0 ? '$hours:${two(minutes)}:${two(rest)}' : '$minutes:${two(rest)}';
}

import 'package:ell_ubill/model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kode ruang acak valid dan bisa dinormalisasi', () {
    final code = newRoomCode();
    expect(code, hasLength(roomCodeLength));
    expect(validRoomCode(code), isTrue);
    expect(normalizeRoomCode('${code.substring(0, 5)}-${code.substring(5)}'), code);
    expect(normalizeRoomCode(roomLink(code)), code);
    expect(validRoomCode('ABC'), isFalse);
  });

  test('tautan YouTube mendukung watch, shorts, live, dan ID', () {
    const id = 'dQw4w9WgXcQ';
    expect(youtubeId('https://www.youtube.com/watch?v=$id&t=10'), id);
    expect(youtubeId('https://youtu.be/$id'), id);
    expect(youtubeId('https://www.youtube.com/shorts/$id'), id);
    expect(youtubeId('https://www.youtube.com/live/$id'), id);
    expect(youtubeId(id), id);
    expect(youtubeId('https://example.com/video'), isNull);
  });

  test('hanya tautan langsung HTTPS yang diterima', () {
    final direct = parseVideoInput('https://example.com/movie.mp4?token=abc');
    expect(direct?.kind, VideoKind.direct);
    expect(parseVideoInput('http://example.com/movie.mp4'), isNull);
    expect(parseVideoInput('https://netflix.com/watch/123'), isNull);
    expect(parseVideoInput('https://example.com/stream', direct: true)?.kind, VideoKind.direct);
  });

  test('ruang menolak peserta ketiga', () {
    final room = RoomState(code: 'ABCDE23456', hostId: 'a', members: const {
      'a': RoomMember(uid: 'a', name: 'Ell'),
      'b': RoomMember(uid: 'b', name: 'Ubill'),
    });
    expect(room.canJoin('a'), isTrue);
    expect(room.canJoin('b'), isTrue);
    expect(room.canJoin('c'), isFalse);
    expect(room.partnerOf('a'), 'b');
  });

  test('posisi sinkron mengikuti waktu dan berhenti saat pause', () {
    final now = DateTime.utc(2026, 1, 1, 12);
    final playing = PlaybackState(playing: true, position: 10, duration: 30, updatedAt: now);
    expect(playing.positionAt(now.add(const Duration(seconds: 5))), 15);
    expect(playing.positionAt(now.add(const Duration(seconds: 40))), 30);
    final paused = PlaybackState(playing: false, position: 12, duration: 30, updatedAt: now);
    expect(paused.positionAt(now.add(const Duration(seconds: 5))), 12);
  });

  test('format waktu menampilkan jam saat perlu', () {
    expect(formatTime(65), '1:05');
    expect(formatTime(3661), '1:01:01');
  });
}

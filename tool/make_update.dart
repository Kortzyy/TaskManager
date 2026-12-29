import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:task_manager/utils/update_file.dart';

// Makes the files with which the app updates itself. The workflow in
// .github/workflows/release.yml runs this for every release:
//
// dart run tool/make_update.dart ToDos.apk earlier updates
//
// For every APK in the folder "earlier", such as 1.16.0.apk, the folder
// "updates" gets a file with only what has changed since then. One more file has
// the whole app in it, for every other version.
Future<void> main(List<String> arguments) async {
  final [newApk, earlier, updates] = arguments;
  final now = File(newApk).readAsBytesSync();
  final nothing = File('$updates/nothing')..createSync(recursive: true);

  Future<void> make(String name, File oldApk) async {
    final update = File('$updates/$name')
      ..writeAsBytesSync(makeUpdate(oldApk.readAsBytesSync(), now));
    // This is what the app does on the phone. It fails if the result is not the
    // same as the new APK.
    final copy = File('$updates/copy');
    await applyUpdate(
      oldApk: oldApk.path,
      update: update.path,
      newApk: copy.path,
    );
    copy.deleteSync();
    stdout.writeln('$name: ${update.lengthSync()} bytes');
  }

  await make(wholeUpdate, nothing);
  for (final apk in Directory(earlier).listSync().whereType<File>()) {
    final version = apk.uri.pathSegments.last.replaceFirst('.apk', '');
    await make(updateFrom(version), apk);
  }
  nothing.deleteSync();
}

// Makes the update that turns [old] into [now].
Uint8List makeUpdate(Uint8List old, Uint8List now) {
  final steps = BytesBuilder();
  final changes = BytesBuilder();
  final newBytes = BytesBuilder();
  for (final step in _Comparison(old, now).steps()) {
    final (:place, :at, :changed, :added, :skipped) = step;
    steps.add(_numbers([changed, added, skipped]));
    changes.add([
      for (var i = 0; i < changed; i++) (now[at + i] - old[place + i]) & 0xFF,
    ]);
    newBytes.add(now.sublist(at + changed, at + changed + added));
  }

  final pack = ZLibCodec(level: 9, memLevel: 9);
  final first = pack.encode(steps.takeBytes());
  final second = pack.encode(changes.takeBytes());
  return (BytesBuilder()
        ..add(sha256.convert(now).bytes)
        ..add(_numbers([first.length, second.length]))
        ..add(first)
        ..add(second)
        ..add(pack.encode(newBytes.takeBytes())))
      .takeBytes();
}

Uint8List _numbers(List<int> numbers) {
  final bytes = ByteData(numbers.length * 4);
  for (final (i, number) in numbers.indexed) {
    bytes.setInt32(i * 4, number, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

// What to do for a stretch of the new file. From [at], it is like the old file
// from [place] for as long as [changed], and then there are [added] new bytes.
typedef _Step = ({int place, int at, int changed, int added, int skipped});

// Finds out how to make a new file out of an old one. It works like bsdiff,
// which is made for programs: https://www.daemonology.net/papers/bsdiff.pdf
class _Comparison {
  _Comparison(this.old, this.now) : _next = Int32List(old.length) {
    for (var place = old.length - _word; place >= 0; place--) {
      final hash = _hashOf(old, place);
      _next[place] = _first[hash];
      _first[hash] = place;
    }
  }

  // The shortest stretch of equal bytes to look for.
  static const _word = 8;

  // In how many places to look for it.
  static const _mostTries = 64;

  final Uint8List old;
  final Uint8List now;

  // Every place in the old file, in a chain for each hash of the word there.
  final _first = Int32List(1 << 24)..fillRange(0, 1 << 24, -1);
  final Int32List _next;

  static int _hashOf(Uint8List bytes, int start) {
    var hash = 0;
    for (var i = start; i < start + _word; i++) {
      hash = ((hash ^ bytes[i]) * 0x01000193) & 0xFFFFFFFF;
    }
    return hash >> 8;
  }

  Iterable<_Step> steps() sync* {
    var place = 0;
    var at = 0;
    var searched = 0;
    while (at < now.length) {
      final better = _findBetter(searched, place - at);
      final nextAt = better?.at ?? now.length;
      final nextPlace = better?.place ?? old.length;
      searched = nextAt + (better?.length ?? 0);

      // Both this stretch and the next one reach into what is between them.
      final gap = nextAt - at;
      var changed = _reach(place, at, 1, math.min(gap, old.length - place));
      var early = better == null
          ? 0
          : _reach(nextPlace, nextAt, -1, math.min(gap, nextPlace));
      final shared = changed + early - gap;
      if (shared > 0) {
        final start = nextAt - early;
        final kept = _share(start, shared, place - at, nextPlace - nextAt);
        changed += kept - shared;
        early -= kept;
      }

      yield (
        place: place,
        at: at,
        changed: changed,
        added: gap - changed - early,
        skipped: better == null ? 0 : nextPlace - early - place - changed,
      );
      place = nextPlace - early;
      at = nextAt - early;
    }
  }

  bool _isSame(int place, int at) =>
      place >= 0 && place < old.length && old[place] == now[at];

  // The next stretch of equal bytes that is a lot better than going on at the
  // same distance from the old file. Null if there is none.
  ({int place, int at, int length})? _findBetter(int at, int distance) {
    // How many bytes of the stretch are right without it as well.
    var same = 0;
    var counted = at;
    while (at < now.length) {
      final (place, length) = _longestAt(at, distance);
      for (counted = math.max(counted, at); counted < at + length; counted++) {
        if (_isSame(counted + distance, counted)) same++;
      }
      if (length > 0 && length == same) {
        at += length;
        same = 0;
        continue;
      }
      // When a stretch is long, looking again at every byte of it would take
      // too much time.
      if (length > same + _word || length > 4096) {
        return (place: place, at: at, length: length);
      }
      if (counted > at && _isSame(at + distance, at)) same--;
      at++;
    }
    return null;
  }

  // The longest stretch of the old file that is equal to the new file here.
  (int, int) _longestAt(int at, int distance) {
    if (at + _word > now.length) return (0, 0);
    var place = at + distance;
    var length = place < 0 ? 0 : _lengthAt(place, at);
    if (length < _word) length = 0;
    var tries = _mostTries;
    for (var i = _first[_hashOf(now, at)]; i >= 0 && tries > 0; i = _next[i]) {
      tries--;
      if (length > 0 && !_isEqualUntil(i, at, length)) continue;
      final other = _lengthAt(i, at);
      if (other > length && other >= _word) (place, length) = (i, other);
    }
    return (place, length);
  }

  // Whether the byte that would make a stretch longer than [length] is equal.
  bool _isEqualUntil(int place, int at, int length) =>
      at + length < now.length && _isSame(place + length, at + length);

  int _lengthAt(int place, int at) {
    final most = math.min(old.length - place, now.length - at);
    var length = 0;
    while (length < most && old[place + length] == now[at + length]) {
      length++;
    }
    return length;
  }

  // How far a stretch goes on in a direction while more than half of its bytes
  // are the same.
  int _reach(int place, int at, int direction, int most) {
    var score = 0;
    var best = 0;
    var reach = 0;
    // Backwards, the first byte is the one before.
    final first = direction < 0 ? -1 : 0;
    for (var i = 0; i < most; i++) {
      final offset = first + i * direction;
      score += old[place + offset] == now[at + offset] ? 1 : -1;
      if (score <= best) continue;
      best = score;
      reach = i + 1;
    }
    return reach;
  }

  // Two stretches meet, and both have these bytes. Says how many of them to
  // leave to the first one.
  int _share(int start, int count, int distance, int nextDistance) {
    var score = 0;
    var best = 0;
    var kept = 0;
    for (var i = start; i < start + count; i++) {
      if (_isSame(i + distance, i)) score++;
      if (_isSame(i + nextDistance, i)) score--;
      if (score <= best) continue;
      best = score;
      kept = i + 1 - start;
    }
    return kept;
  }
}

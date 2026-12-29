import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

// An update file turns the APK on the phone into the APK of a newer version, so
// that nobody has to download what both have in common. tool/make_update.dart
// makes these files.
//
// It starts with the SHA-256 of the new APK, and the sizes of the first two of
// its three parts. Every part is compressed:
//
// - The steps, with three numbers each: how many bytes to change, how many new
//   ones come after them, and how many of the old ones to skip then.
// - The changes, which are added to the old bytes. Most of the code stays the
//   same in a new version and only moves. Then nothing but the addresses in it
//   change, and the rest is a zero here, which takes hardly any space.
// - The new bytes.

// The name of the update for one earlier version, on the page of a release.
String updateFrom(String version) => 'from-$version.update';

// The update for any version. It has the whole app in it.
const wholeUpdate = 'whole-app.update';

// The size of what comes before the parts.
const _headerSize = 40;

// Makes the new APK. Throws a [FormatException] if the update is damaged, or if
// it was made for another old APK.
Future<void> applyUpdate({
  required String oldApk,
  required String update,
  required String newApk,
}) async {
  final Uint8List sum;
  final ByteData steps;
  final int changesAt;
  final int newBytesAt;
  final start = File(update).openSync();
  try {
    final header = start.readSync(_headerSize);
    if (header.length < _headerSize) throw const FormatException('Too short');
    final sizes = ByteData.sublistView(header, 32);
    changesAt = _headerSize + sizes.getUint32(0, Endian.little);
    newBytesAt = changesAt + sizes.getUint32(4, Endian.little);
    if (newBytesAt > start.lengthSync()) {
      throw const FormatException('Too short');
    }
    sum = Uint8List.sublistView(header, 0, 32);
    steps = ByteData.sublistView(
      Uint8List.fromList(zlib.decode(start.readSync(changesAt - _headerSize))),
    );
  } finally {
    start.closeSync();
  }

  final changes = _Part(update, changesAt, newBytesAt);
  final newBytes = _Part(update, newBytesAt);
  final from = File(oldApk).openSync();
  final to = File(newApk).openSync(mode: FileMode.write);
  try {
    for (var step = 0; step < steps.lengthInBytes; step += 12) {
      int number(int i) => steps.getInt32(step + 4 * i, Endian.little);

      for (var left = number(0); left > 0;) {
        final bytes = await changes.next(left);
        final old = from.readSync(bytes.length);
        if (old.length < bytes.length) throw const FormatException('Wrong APK');
        for (var i = 0; i < bytes.length; i++) {
          bytes[i] += old[i];
        }
        to.writeFromSync(bytes);
        left -= bytes.length;
      }
      for (var left = number(1); left > 0;) {
        final bytes = await newBytes.next(left);
        to.writeFromSync(bytes);
        left -= bytes.length;
      }
      from.setPositionSync(from.positionSync() + number(2));
    }
  } finally {
    from.closeSync();
    to.closeSync();
    await changes.close();
    await newBytes.close();
  }

  if (await sha256.bind(File(newApk).openRead()).first != Digest(sum)) {
    throw const FormatException('Wrong APK');
  }
}

// A part of an update file. It is unpacked bit by bit, because a whole app is a
// lot to keep in memory.
class _Part {
  _Part(String update, int start, [int? end])
    : _chunks = StreamIterator(
        File(update).openRead(start, end).transform(zlib.decoder),
      );

  final StreamIterator<List<int>> _chunks;
  List<int> _chunk = const [];
  int _taken = 0;

  // At least one of the next bytes, and at most this many.
  Future<Uint8List> next(int most) async {
    while (_taken == _chunk.length) {
      if (!await _chunks.moveNext()) throw const FormatException('Too short');
      _chunk = _chunks.current;
      _taken = 0;
    }
    final start = _taken;
    _taken = math.min(start + most, _chunk.length);
    return Uint8List.fromList(_chunk.sublist(start, _taken));
  }

  Future<void> close() async => _chunks.cancel();
}

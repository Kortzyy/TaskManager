import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'phone.dart';
import 'update_check.dart';
import 'update_file.dart';

// How long to wait for the next bit of a download.
const _patience = Duration(seconds: 20);

// The APK of a version that is ready to install. Null if there is none.
Future<String?> readyUpdate(String version) async {
  final folder = await Phone.updateFolder();
  if (folder == null) return null;
  final apk = _apkOf(version, folder);
  return apk.existsSync() ? apk.path : null;
}

File _apkOf(String version, String folder) =>
    File('$folder/ToDos-$version.apk');

// Downloads an update, and makes the new APK with it. Returns the path of that
// APK. On the way, [onProgress] gets the number of bytes that are there.
//
// Throws a [FormatException] if the update doesn't fit on this app, and a
// [FileSystemException] if the phone can't keep it. Every other exception is
// about the connection.
Future<String> downloadUpdate(
  String version,
  UpdateFile file, {
  required void Function(int bytes) onProgress,
}) async {
  final oldApk = await Phone.installedApk();
  final folder = await Phone.updateFolder();
  if (oldApk == null || folder == null) {
    throw const FileSystemException('There is no APK here');
  }
  // The update before this one only takes up space.
  final directory = Directory(folder);
  if (directory.existsSync()) directory.deleteSync(recursive: true);
  directory.createSync(recursive: true);

  final update = File('$folder/update');
  final unfinished = File('$folder/unfinished');
  try {
    await _download(file, update, onProgress);
    // This takes a few seconds, so it is done on the side. The APK only gets its
    // name when it is complete.
    await compute(_apply, (oldApk, update.path, unfinished.path));
    return unfinished.renameSync(_apkOf(version, folder).path).path;
  } finally {
    for (final file in [update, unfinished]) {
      if (file.existsSync()) file.deleteSync();
    }
  }
}

Future<void> _apply((String, String, String) paths) {
  final (oldApk, update, newApk) = paths;
  return applyUpdate(oldApk: oldApk, update: update, newApk: newApk);
}

Future<void> _download(
  UpdateFile file,
  File to,
  void Function(int bytes) onProgress,
) async {
  final client = http.Client();
  final writer = await to.open(mode: FileMode.write);
  try {
    final answer = await client
        .send(http.Request('GET', file.link))
        .timeout(_patience);
    if (answer.statusCode != 200) {
      throw http.ClientException('Status ${answer.statusCode}', file.link);
    }
    var bytes = 0;
    await for (final chunk in answer.stream.timeout(_patience)) {
      await writer.writeFrom(chunk);
      onProgress(bytes += chunk.length);
    }
    if (bytes != file.size) {
      throw http.ClientException('$bytes of ${file.size} bytes', file.link);
    }
  } finally {
    client.close();
    await writer.close();
  }
}

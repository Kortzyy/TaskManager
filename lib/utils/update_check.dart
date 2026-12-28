import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'app_version.dart';

const _repository = 'Kortzyy/TaskManager';

// The page of the last release, for when the app can't look it up by itself.
final downloadPage = Uri.https('github.com', '/$_repository/releases/latest');

sealed class UpdateResult {
  const UpdateResult();
}

// This is the last version, or nothing has been released yet.
class UpToDate extends UpdateResult {
  const UpToDate();
}

class UpdateAvailable extends UpdateResult {
  const UpdateAvailable(this.version, this.link);

  final String version;
  final Uri link;
}

class NoConnection extends UpdateResult {
  const NoConnection();
}

// GitHub didn't say what the last version is. It answers 60 times an hour per
// internet connection, and many people on mobile data share one.
class NoAnswer extends UpdateResult {
  const NoAnswer();
}

// Asks GitHub for the last release of the app. The tag of a release is its
// version, such as v1.14.0, and the APK file is attached to it.
Future<UpdateResult> checkForUpdate() async {
  final http.Response response;
  try {
    response = await http
        .get(
          Uri.https('api.github.com', '/repos/$_repository/releases/latest'),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2026-03-10',
          },
        )
        .timeout(const Duration(seconds: 10));
  } on Exception {
    return const NoConnection();
  }

  return switch (response.statusCode) {
    200 => _compare(response.body),
    404 => const UpToDate(),
    _ => const NoAnswer(),
  };
}

UpdateResult _compare(String body) {
  try {
    if (jsonDecode(body) case {
      'tag_name': final String tag,
      'html_url': final String page,
      'assets': final List<Object?> files,
    }) {
      final version = versionIn(tag);
      if (!isNewer(version, appVersion)) return const UpToDate();

      final apks = [
        for (final file in files)
          if (file case {
            'name': final String name,
            'browser_download_url': final String link,
          } when name.endsWith('.apk'))
            link,
      ];
      // The page shows what there is if there isn't exactly one file to choose.
      final isDirect =
          defaultTargetPlatform == TargetPlatform.android && apks.length == 1;
      return UpdateAvailable(version, Uri.parse(isDirect ? apks.single : page));
    }
  } on FormatException {
    // Not an answer that the app understands.
  }
  return const NoAnswer();
}

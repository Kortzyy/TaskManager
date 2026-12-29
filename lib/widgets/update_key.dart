import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/phone.dart';
import '../utils/update_check.dart';
import '../utils/update_download.dart';
import 'progress_line.dart';
import 'wide_key.dart';

// A key that looks for a newer version of the app, with a message below it.
// When there is one, the same key downloads what has changed, and then lets the
// phone install it.
class UpdateKey extends StatefulWidget {
  const UpdateKey({super.key});

  @override
  State<UpdateKey> createState() => _UpdateKeyState();
}

class _UpdateKeyState extends State<UpdateKey>
    with SingleTickerProviderStateMixin {
  // Turns the icon while the app is busy.
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  static const _idleMessage = 'Goes online only when you tap it.';

  bool _isChecking = false;
  UpdateResult? _result;
  String _message = _idleMessage;

  // What the app can update itself with. A file that didn't fit is taken off
  // this list, and without any file, the browser has to do it.
  List<UpdateFile> _files = const [];

  // How much of the first file is there. Null while nothing is downloaded.
  int? _bytes;

  // The new version, once it is ready to install.
  String? _apk;

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _press() {
    if (_isChecking || _bytes != null) return;
    switch (_result) {
      case UpdateAvailable() when _apk != null:
        _install();
      case UpdateAvailable(:final version) when _files.isNotEmpty:
        _update(version);
      case UpdateAvailable(:final link):
        _open(link, message: 'Open the downloaded file to install it.');
      case NoAnswer():
        _open(downloadPage);
      case null || UpToDate() || NoConnection():
        _check();
    }
  }

  void _startTurning() {
    if (!MediaQuery.disableAnimationsOf(context)) _turn.repeat();
  }

  Future<void> _check() async {
    setState(() {
      _isChecking = true;
      _message = '';
    });
    _startTurning();
    final result = await checkForUpdate();
    _files = result is UpdateAvailable ? result.files : const [];
    // It is still there if you didn't install it the last time.
    _apk = result is UpdateAvailable && _files.isNotEmpty
        ? await readyUpdate(result.version)
        : null;
    if (!mounted) return;

    _turn.reset();
    setState(() {
      _isChecking = false;
      _result = result;
      _message = switch (result) {
        UpToDate() => 'You have the latest version.',
        UpdateAvailable() => _offer,
        NoConnection() => 'Check your internet and try again.',
        NoAnswer() => "Couldn't check right now.",
      };
    });
    switch (result) {
      case UpToDate() || UpdateAvailable():
        Haptics.success();
      case NoConnection() || NoAnswer():
        Haptics.error();
    }
  }

  // What the next tap is going to do for the newer version.
  String get _offer => switch (_files.firstOrNull) {
    _ when _apk != null => 'It is ready to install.',
    null => 'There is a newer version.',
    UpdateFile(:final size, isWholeApp: true) =>
      'The whole app this time: ${_megabytes(size)}.',
    UpdateFile(:final size) => 'Only what has changed: ${_megabytes(size)}.',
  };

  Future<void> _update(String version) async {
    setState(() {
      _bytes = 0;
      _message = '';
    });
    _startTurning();
    try {
      _apk = await downloadUpdate(
        version,
        _files.first,
        onProgress: (bytes) {
          if (mounted) setState(() => _bytes = bytes);
        },
      );
      _message = _offer;
    } on FormatException {
      // It was made for another APK than the one on this phone.
      _files = _files.sublist(1);
      _message = _files.isEmpty ? _useBrowser : _offer;
    } on FileSystemException catch (error) {
      const noSpaceLeft = 28;
      if (error.osError?.errorCode == noSpaceLeft) {
        _message = 'Your phone needs more free space.';
      } else {
        _files = const [];
        _message = _useBrowser;
      }
    } on Exception {
      _message = 'Check your internet and try again.';
    }
    if (!mounted) return;

    _turn.reset();
    setState(() => _bytes = null);
    if (_apk == null) {
      Haptics.error();
      return;
    }
    Haptics.success();
    // The phone doesn't let an app open anything while you are in another one.
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == AppLifecycleState.resumed) await _install();
  }

  static const _useBrowser = "Didn't work. Tap to use your browser.";

  // The phone asks if it may install the new version, and then does the rest.
  Future<void> _install() async {
    final isAsking = await Phone.install(_apk!);
    if (!mounted) return;
    setState(() {
      if (isAsking) {
        _message = 'Allow ToDos to install apps if asked.';
      } else {
        _apk = null;
        _files = const [];
        _message = _useBrowser;
      }
    });
  }

  // Opens the link, or copies it on a phone without a browser.
  Future<void> _open(Uri link, {String message = ''}) async {
    final isOpen = await Phone.openLink(link);
    if (!isOpen) await Clipboard.setData(ClipboardData(text: '$link'));
    if (!mounted) return;
    setState(() {
      _message = isOpen ? message : 'Link copied. Paste it in your browser.';
      // Maybe GitHub does answer the next time.
      if (_result is NoAnswer) _result = null;
    });
  }

  // The unit stays on the same line as the number.
  static String _megabytes(int bytes) =>
      '${math.max(bytes / 1000000, 0.1).toStringAsFixed(1)}\u00A0MB';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _key(),
        const SizedBox(height: 10),
        // The space is always there, so nothing moves when it is needed.
        if (_bytes case final bytes?)
          _progress(bytes, _files.first.size)
        else
          Semantics(
            liveRegion: _message != _idleMessage,
            child: Text(_message, style: context.text.caption),
          ),
      ],
    );
  }

  Widget _key() {
    final (label, icon) = switch (_result) {
      _ when _isChecking => ('Checking…', Icons.refresh_rounded),
      _ when _bytes != null => ('Updating…', Icons.refresh_rounded),
      UpdateAvailable(:final version) when _apk != null => (
        'Install version $version',
        Icons.install_mobile_rounded,
      ),
      UpdateAvailable(:final version) => (
        'Update to version $version',
        Icons.upgrade_rounded,
      ),
      NoAnswer() => ('Open the download page', Icons.open_in_new_rounded),
      _ => ('Check for updates', Icons.refresh_rounded),
    };

    // The key lights up when there is a newer version.
    return TweenAnimationBuilder(
      tween: Tween(end: _result is UpdateAvailable ? 1.0 : 0.0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240),
      builder: (context, light, icon) =>
          WideKey(label: label, icon: icon!, violet: light, onTap: _press),
      child: RotationTransition(turns: _turn, child: Icon(icon, size: 26)),
    );
  }

  Widget _progress(int bytes, int size) => ProgressLine(
    part: bytes / size,
    label: bytes < size
        ? '${(bytes / 1000000).toStringAsFixed(1)} of ${_megabytes(size)}'
        : 'Almost ready…',
  );
}

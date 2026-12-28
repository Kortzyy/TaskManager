import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/app_version.dart';
import '../utils/browser.dart';
import '../utils/haptics.dart';
import '../utils/update_check.dart';
import 'app_logo.dart';
import 'key_button.dart';
import 'surface.dart';

// The version of the app, and a key that looks for a newer one. When there is a
// newer version, the same key downloads it.
class AboutApp extends StatefulWidget {
  const AboutApp({super.key});

  @override
  State<AboutApp> createState() => _AboutAppState();
}

class _AboutAppState extends State<AboutApp>
    with SingleTickerProviderStateMixin {
  // Turns the icon while the app waits for an answer.
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  bool _isChecking = false;
  UpdateResult? _result;
  String _message = '';

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _press() {
    if (_isChecking) return;
    switch (_result) {
      case UpdateAvailable(:final link):
        _open(link, message: 'Open the downloaded file to install it.');
      case NoAnswer():
        _open(downloadPage);
      case null || UpToDate() || NoConnection():
        _check();
    }
  }

  Future<void> _check() async {
    setState(() {
      _isChecking = true;
      _message = '';
    });
    if (!MediaQuery.disableAnimationsOf(context)) _turn.repeat();
    final result = await checkForUpdate();
    if (!mounted) return;

    _turn.reset();
    setState(() {
      _isChecking = false;
      _result = result;
      _message = switch (result) {
        UpToDate() => 'You have the latest version.',
        UpdateAvailable() => 'There is a newer version.',
        NoConnection() => "Couldn't connect. Check your internet.",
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

  // Opens the link, or copies it on a phone without a browser.
  Future<void> _open(Uri link, {String message = ''}) async {
    final isOpen = await Browser.open(link);
    if (!isOpen) await Clipboard.setData(ClipboardData(text: '$link'));
    if (!mounted) return;
    setState(() {
      _message = isOpen ? message : 'Link copied. Paste it in your browser.';
      // Maybe GitHub does answer the next time.
      if (_result is NoAnswer) _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const AppLogo(size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ToDos', style: AppText.heading),
                  Text('Version $appVersion', style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _updateKey(),
        const SizedBox(height: 10),
        // The space is always there, so nothing moves when it is needed.
        Semantics(
          liveRegion: _message.isNotEmpty,
          child: Text(_message, style: AppText.caption),
        ),
      ],
    );
  }

  Widget _updateKey() {
    final (label, icon) = switch (_result) {
      _ when _isChecking => ('Checking…', Icons.refresh_rounded),
      UpdateAvailable(:final version) => (
        'Download version $version',
        Icons.download_rounded,
      ),
      NoAnswer() => ('Open the download page', Icons.open_in_new_rounded),
      _ => ('Check for updates', Icons.refresh_rounded),
    };
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);

    // The key lights up when there is something to download.
    return TweenAnimationBuilder(
      tween: Tween(end: _result is UpdateAvailable ? 1.0 : 0.0),
      duration: fade,
      builder: (context, light, child) => KeyButton(
        onTap: _press,
        style: SurfaceStyle.lerp(
          SurfaceStyle.key,
          SurfaceStyle.violetKey,
          light,
        ),
        radius: 20,
        child: child!,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: AnimatedSwitcher(
            duration: fade,
            child: Row(
              key: ValueKey(label),
              children: [
                Expanded(child: Text(label, style: AppText.title)),
                const SizedBox(width: 12),
                RotationTransition(turns: _turn, child: Icon(icon, size: 26)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

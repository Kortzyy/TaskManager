import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/app_version.dart';
import '../utils/haptics.dart';
import '../utils/phone.dart';
import '../utils/update_check.dart';
import 'app_logo.dart';
import 'wide_key.dart';

// What the app is, who made it, its version, and a key that looks for a newer
// one. When there is a newer version, the same key downloads it.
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
  static const _idleMessage = 'Goes online only when you tap it.';

  bool _isChecking = false;
  UpdateResult? _result;
  String _message = _idleMessage;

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

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppGrid.cardPadding,
        20,
        AppGrid.cardPadding,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('About', style: text.accent.copyWith(fontSize: 16)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const AppLogo(size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ToDos', style: text.heading),
                    Text('By Kortzyy', style: text.caption),
                    Text('Version $appVersion', style: text.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'A to-do list that you cross out with your finger. It reminds you '
            'one day before a task is due.',
            style: text.caption.copyWith(height: 1.45),
          ),
          const SizedBox(height: 20),
          _updateKey(),
          const SizedBox(height: 10),
          // The space is always there, so nothing moves when it is needed.
          Semantics(
            liveRegion: _message != _idleMessage,
            child: Text(_message, style: text.caption),
          ),
        ],
      ),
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

    // The key lights up when there is something to download.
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
}

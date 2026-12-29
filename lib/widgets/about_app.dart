import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/app_version.dart';
import 'app_logo.dart';
import 'update_key.dart';

// What the app is, who made it, its version, and a key that updates it.
class AboutApp extends StatelessWidget {
  const AboutApp({super.key});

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
          const UpdateKey(),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/phone.dart';
import '../widgets/about_app.dart';
import '../widgets/backup_keys.dart';
import '../widgets/bell_key.dart';
import '../widgets/light_switch.dart';
import '../widgets/page_column.dart';
import '../widgets/surface.dart';

// The More tab: the light mode, the backups, and everything about the app
// itself.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding:
          MediaQuery.paddingOf(context) +
          const EdgeInsets.only(top: 20, bottom: 24),
      children: [
        const PageColumn(
          child: PageTitle(
            'More',
            leading: PageTitle.logo,
            trailing: BellKey(),
          ),
        ),
        const SizedBox(height: 16),
        const PageColumn(child: _Card(child: _LightMode())),
        const SizedBox(height: 16),
        if (Phone.isAndroid) ...const [
          PageColumn(child: _Card(child: BackupKeys())),
          SizedBox(height: 16),
        ],
        const PageColumn(child: _Card(child: AboutApp())),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Surface(
    style: context.surfaces.panel,
    radius: 26,
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class _LightMode extends StatelessWidget {
  const _LightMode();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    void change() {
      Haptics.press();
      settings.setLight(!settings.isLight);
    }

    return Semantics(
      container: true,
      label: 'Light mode',
      toggled: settings.isLight,
      onTap: change,
      excludeSemantics: true,
      child: InkWell(
        onTap: change,
        borderRadius: BorderRadius.circular(26),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppGrid.cardPadding,
            vertical: 16,
          ),
          child: Row(
            children: [
              Expanded(child: Text('Light mode', style: context.text.title)),
              const SizedBox(width: 12),
              LightSwitch(isLight: settings.isLight),
            ],
          ),
        ),
      ),
    );
  }
}

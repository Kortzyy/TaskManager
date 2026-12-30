import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

// Asks before something gets lost, and says whether to go on.
Future<bool> askBeforeLosing(
  BuildContext context,
  String question, {
  String? details,
  required String yes,
  required String no,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) {
      final colors = context.colors;
      final text = context.text;
      return AlertDialog(
        backgroundColor: colors.message,
        title: Text(question, style: text.heading),
        content: details == null
            ? null
            : Text(details, style: text.caption.copyWith(height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              yes,
              style: text.accent.copyWith(color: colors.dangerText),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(no, style: text.accent),
          ),
        ],
      );
    },
  );
  return answer ?? false;
}

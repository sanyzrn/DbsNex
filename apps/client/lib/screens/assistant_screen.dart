import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../widgets/assistant_settings.dart';

/// The same compact settings used in the assistant's chat panel.
class AssistantScreen extends StatelessWidget {
  const AssistantScreen({super.key, required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.assistant)),
      body: NexScrollFrame(
        child: AssistantSettingsBody(
          preferences: preferences,
          extraAccessRows: [
            ExpansionTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: Text(l10n.assistantPermissionsGroup),
              children: [
                ListTile(
                  leading: const Icon(Icons.search_outlined),
                  title: Text(l10n.assistantPermissionsReadTitle),
                  subtitle: Text(l10n.assistantPermissionsReadSubtitle),
                ),
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: Text(l10n.assistantPermissionsWriteTitle),
                  subtitle: Text(l10n.assistantPermissionsWriteSubtitle),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

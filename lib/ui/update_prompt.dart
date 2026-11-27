import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/strings.dart';
import '../services/updates.dart';

/// The update dialog itself, shared by the automatic check and the manual one
/// in the profile.
///
/// Returns true when the person chose to update.
Future<bool> showUpdateDialog(BuildContext context, UpdateInfo info) async {
  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Row(
          children: [
            Icon(Icons.system_update_alt_rounded, color: scheme.primary),
            const SizedBox(width: 10),
            const Expanded(child: Text(S.updateTitle)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'نسخة ${info.versionName} جاهزة.',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (info.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(info.notes),
            ],
            const SizedBox(height: 12),
            Text(S.updateHowTo, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(S.updateLater),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(S.updateNow),
          ),
        ],
      );
    },
  );
  return accepted ?? false;
}

Future<void> openUpdate(BuildContext context, UpdateInfo info) async {
  final opened = await launchUrl(
    Uri.parse(info.apkUrl),
    mode: LaunchMode.externalApplication,
  );
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text(S.updateFailed)));
  }
}

/// Silent check used on launch and on resume.
Future<void> maybePromptForUpdate(BuildContext context) async {
  final info = await Updates.check();
  if (info == null || !context.mounted) return;
  if (await showUpdateDialog(context, info) && context.mounted) {
    await openUpdate(context, info);
  }
}

/// Explicit check from the profile: says so when there is nothing to install.
Future<void> checkForUpdateNow(BuildContext context) async {
  final info = await Updates.check();
  if (!context.mounted) return;
  if (info == null) {
    final version = await Updates.currentVersionLabel();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('${S.upToDate} ($version)')));
    return;
  }
  if (await showUpdateDialog(context, info) && context.mounted) {
    await openUpdate(context, info);
  }
}

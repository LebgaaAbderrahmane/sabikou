import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/strings.dart';
import '../services/updates.dart';

/// Checks once per app launch and offers a newer build if one is published.
///
/// The whole feature is optional: a failed check is silent, and "later" costs
/// nothing but the reminder next time the app is opened.
Future<void> maybePromptForUpdate(BuildContext context) async {
  final info = await Updates.check();
  if (info == null || !context.mounted) return;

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
            Text(
              S.updateHowTo,
              style: Theme.of(context).textTheme.bodySmall,
            ),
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

  if (accepted != true || !context.mounted) return;

  final opened = await launchUrl(
    Uri.parse(info.apkUrl),
    mode: LaunchMode.externalApplication,
  );
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(S.updateFailed)),
    );
  }
}

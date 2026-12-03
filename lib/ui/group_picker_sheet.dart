import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../domain/entities.dart';

/// A calm bottom sheet for choosing which group an action belongs to.
Future<Group?> pickGroup(
  BuildContext context, {
  required List<Group> groups,
  required String title,
}) {
  return showModalBottomSheet<Group>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final group in groups)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  Icons.groups_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(group.name),
                subtitle: Text(
                  S.membersLabel(group.memberIds.length),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                onTap: () => Navigator.of(context).pop(group),
              ),
            ),
        ],
      ),
    ),
  );
}

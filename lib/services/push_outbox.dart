import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../domain/entities.dart';

/// Writes one outbox document for the sender Worker to pick up.
///
/// This is deliberately fire-and-forget: creating a challenge or a material
/// must never fail because a notification could not be queued.
class PushOutbox {
  PushOutbox._();

  static Future<void> groupEvent({
    required Group group,
    required String type,
    required String title,
    required String body,
    String? excludeUid,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final targets = group.memberIds
        .where((id) => id != (excludeUid ?? uid))
        .toList();
    if (targets.isEmpty) return;
    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'groupId': group.id,
        'type': type,
        'title': title,
        'body': body,
        'targetUids': targets,
        'pending': true,
        'dueAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': uid,
        'sentCount': 0,
      });
    } catch (error) {
      debugPrint('push outbox failed: $error');
    }
  }
}

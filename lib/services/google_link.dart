import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../core/app_config.dart';

class GoogleLinkNotConfigured implements Exception {
  const GoogleLinkNotConfigured();
}

/// Google identity, in two distinct shapes:
///
/// - [link] upgrades the current anonymous account in place. History stays.
/// - [signIn] replaces an anonymous session with an existing Google account,
///   which is what recovery on a new phone needs: the person must land back on
///   their old uid, not a fresh one.
class GoogleLink {
  GoogleLink._();

  static bool _initialized = false;

  /// True while a restore is in flight. The bootstrap provider creates an
  /// anonymous account whenever it sees a null user; without this it would race
  /// the Google sign-in and land the person on a brand-new account instead of
  /// their old one.
  static bool restoring = false;

  static Future<void> _ensureInitialized() async {
    if (_initialized) return;
    if (!AppConfig.googleLinkEnabled) {
      throw const GoogleLinkNotConfigured();
    }
    await GoogleSignIn.instance.initialize(
      // The web SDK wants an explicit clientId; Android resolves it from
      // google-services.json and only needs the server client id for the token.
      clientId: kIsWeb ? AppConfig.googleServerClientId : null,
      serverClientId: AppConfig.googleServerClientId,
    );
    _initialized = true;
  }

  static Future<OAuthCredential> _credential() async {
    await _ensureInitialized();
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('no_id_token');
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  /// Keeps the current uid and attaches Google to it.
  static Future<void> link() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no_user');

    if (kIsWeb) {
      // A popup keeps the credential in this page's own storage. The redirect
      // flow hands it back through firebaseapp.com, which browser cookie
      // partitioning now blocks — the person sees the Google chooser and then
      // lands back here signed out.
      await user.linkWithPopup(GoogleAuthProvider());
      return;
    }

    final credential = await _credential();
    final result = await user.linkWithCredential(credential);
    // The cached user object from authStateChanges is stale after linking; the
    // UI keys off providerData, so refresh it before we report success.
    await result.user?.reload();
    debugPrint(
      'google link: uid=${result.user?.uid} '
      'providers=${result.user?.providerData.map((p) => p.providerId).toList()}',
    );
  }

  /// Recovery: signs out the anonymous session first, so Google signs into the
  /// existing account instead of linking to a throwaway one.
  static Future<void> signIn() async {
    if (kIsWeb) {
      // Popup, not redirect: see the note in [link]. Called straight from the
      // tap handler so Safari still treats it as a user gesture.
      final provider = GoogleAuthProvider();
      restoring = true;
      try {
        await FirebaseAuth.instance.signOut();
        await FirebaseAuth.instance.signInWithPopup(provider);
        await FirebaseAuth.instance.currentUser?.reload();
      } finally {
        restoring = false;
      }
      return;
    }

    final credential = await _credential();
    restoring = true;
    try {
      await FirebaseAuth.instance.signOut();
      await FirebaseAuth.instance.signInWithCredential(credential);
      await FirebaseAuth.instance.currentUser?.reload();
      debugPrint(
        'google restore: uid=${FirebaseAuth.instance.currentUser?.uid}',
      );
    } finally {
      restoring = false;
      // If the restore failed we are left signed out, and nothing would
      // recreate a session because bootstrap skipped while `restoring` was set.
      if (FirebaseAuth.instance.currentUser == null) {
        await FirebaseAuth.instance.signInAnonymously();
      }
    }
  }

  static bool isLinked(User? user) {
    if (user == null) return false;
    return user.providerData.any((info) => info.providerId == 'google.com');
  }
}

/// Short, human-reportable reason for a failed Google flow.
String googleErrorCode(Object error) {
  if (error is FirebaseAuthException) return error.code;
  final text = error.toString();
  return text.length > 80 ? text.substring(0, 80) : text;
}

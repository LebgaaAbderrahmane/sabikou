import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
    final credential = await _credential();
    await user.linkWithCredential(credential);
  }

  /// Recovery: signs out the anonymous session first, so Google signs into the
  /// existing account instead of linking to a throwaway one.
  static Future<void> signIn() async {
    final credential = await _credential();
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInWithCredential(credential);
  }

  static bool isLinked(User? user) {
    if (user == null) return false;
    return user.providerData.any((info) => info.providerId == 'google.com');
  }
}

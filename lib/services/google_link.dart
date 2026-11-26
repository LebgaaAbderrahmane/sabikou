import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/app_config.dart';

class GoogleLinkNotConfigured implements Exception {
  const GoogleLinkNotConfigured();
}

/// Upgrades the anonymous account in place, so history survives a new phone.
///
/// Uses `linkWithCredential` rather than `signInWithCredential`: signing in
/// would hand the person a *different* uid and orphan every check-in.
class GoogleLink {
  GoogleLink._();

  static bool _initialized = false;

  static Future<void> link() async {
    if (!AppConfig.googleLinkEnabled) {
      throw const GoogleLinkNotConfigured();
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no_user');

    if (!_initialized) {
      await GoogleSignIn.instance.initialize(
        serverClientId: AppConfig.googleServerClientId,
      );
      _initialized = true;
    }

    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('no_id_token');

    final credential = GoogleAuthProvider.credential(idToken: idToken);
    await user.linkWithCredential(credential);
  }

  static bool isLinked(User? user) {
    if (user == null) return false;
    return user.providerData.any((info) => info.providerId == 'google.com');
  }
}

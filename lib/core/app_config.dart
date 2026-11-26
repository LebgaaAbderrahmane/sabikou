/// Build-time configuration.
///
/// `GOOGLE_SERVER_CLIENT_ID` is the *Web client ID* from the Firebase console
/// (Authentication → Google → Web SDK configuration). Android needs it to mint
/// an ID token for Google Sign-In, so account linking stays hidden until it is
/// provided:
///
///   flutter build apk --dart-define=GOOGLE_SERVER_CLIENT_ID=1234-abc.apps.googleusercontent.com
class AppConfig {
  AppConfig._();

  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  static bool get googleLinkEnabled => googleServerClientId.isNotEmpty;
}

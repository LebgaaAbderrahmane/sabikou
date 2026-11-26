# Security notes

## The "Google API Key" alert

GitHub flagged `lib/firebase_options.dart` because it contains a string starting
with `AIza…`. That string is a **Firebase API key**, and it is not a secret.

Every Firebase app ships its API key inside the client: web bundles, iOS
`GoogleService-Info.plist`, Android `google-services.json`, and every APK. It
identifies *the project*, not *the user*. It cannot read or write data on its
own — every Firestore request must carry a Firebase ID token, and the rules in
`firestore.rules` decide what that token may do.

What actually protects this app:

1. **Rules, not the key.** Check-ins live under `users/{uid}/days` and are
   readable only by their owner, so no member can read another member's dates
   even with a modified client. Cross-member data exists only as weekly
   aggregates in `groups/{gid}/weeks/{ws}/scores/{uid}`.
2. **Anonymous identity.** A caller without a token gets nothing.
3. **Join codes are not listable** (`list` is denied on `groupCodes`) and are
   6 characters from a 32-symbol alphabet, so a code cannot be enumerated.
4. **No billing.** The project is on Spark, so a leaked key cannot generate a
   bill. The worst case is quota exhaustion, which is a denial of service, not
   data loss.

The rules are not just reviewed: 24 checks run against the real rules file in
`test/rules/` (create, join, leave, promote, cross-member reads, score forgery,
settings changes).

**Recommended action:** dismiss the GitHub alert as *used in tests* / *not a
secret*. Do **not** rotate the key: rotation issues a new public identifier and
does not improve security, while invalidating every build already handed out.

## Optional hardening (do it once the signing key is final)

Restrict the key so it can only be used by your signed app, in Google Cloud
Console → **APIs & Services → Credentials → the browser/Android key**:

- **Application restrictions:** Android apps → package `dev.abdou.sabikou` →
  add your signing SHA-1.
- **API restrictions:** limit to `Identity Toolkit API`, `Cloud Firestore API`,
  `Firebase Installations API`, `Token Service API` (and `Google Identity`
  services if Google sign-in is enabled).

Delay this until you stop rebuilding with the debug keystore. A wrong
fingerprint produces opaque "API key not valid" errors, and there is no way to
test it from a terminal — the failure only shows up on a phone.

## What must never enter this repository

- A service-account JSON key (`"type": "service_account"`).
- A real signing keystore or its passwords.
- `.env` files with third-party tokens.

None of these exist in the project today. `google-services.json`,
`firebase_options.dart` and `firebase.json` are all client configuration and are
safe to commit.

## Rules test

```bash
# needs Java 21 for the emulator
cd test/rules && npm install
firebase emulators:start --only firestore --project sabikou-app &
npm test
```

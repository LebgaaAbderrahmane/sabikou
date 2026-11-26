# Setup

Everything below is done once. The Firebase project `sabikou-app` already
exists, the Android app is registered, Firestore is created in `europe-west1`,
and the security rules are deployed.

## 1. Required: enable anonymous sign-in

The app cannot start without this — unknown users sign in anonymously on first
launch.

1. Open <https://console.firebase.google.com/project/sabikou-app/authentication>
2. Click **Get started**
3. **Sign-in method** → **Anonymous** → toggle on → **Save**

Anonymous auth is free on Spark. (The REST API cannot do this step on the free
plan: initialising Identity Platform programmatically requires billing, while
the console does not.)

## 2. Optional: Google account linking

Lets a member keep their history after changing phone or reinstalling. Skip it
and the button in حسابي stays disabled with a short notice.

1. **Authentication → Sign-in method → Google → Enable**, pick a support email.
2. Add your signing certificate fingerprint:
   ```bash
   keytool -list -v -keystore ~/.android/debug.keystore \
     -alias androiddebugkey -storepass android -keypass android | grep SHA1
   ```
   Paste it into **Project settings → Your apps → Android → Add fingerprint**.
   Rebuild and reinstall the app afterwards.
3. **Authentication → Sign-in method → Google → Web SDK configuration** → copy
   the **Web client ID**.
4. Build with it:
   ```bash
   flutter build apk --release \
     --dart-define=GOOGLE_SERVER_CLIENT_ID=1234-abc.apps.googleusercontent.com
   ```

Release builds currently sign with the debug keystore, so the debug SHA-1 is
the one that matters. Before any public release, generate a real keystore and
update `android/app/build.gradle.kts`.

## 3. Deploying rules after a change

```bash
firebase deploy --only firestore:rules --project sabikou-app
```

## 4. Database region

Firestore is in `europe-west1`, chosen as the best compromise for the Maghreb
and the Gulf (roughly 50–140 ms). The location is permanent. If the group is
somewhere else, this is the only moment it is cheap to change:

```bash
firebase firestore:databases:delete "(default)" --project sabikou-app --force
# wait ~5 minutes for the id to be released
firebase firestore:databases:create "(default)" \
  --location me-central1 --project sabikou-app
firebase deploy --only firestore:rules --project sabikou-app
```

## 5. Handing out the app

```bash
flutter build apk --release --split-per-abi
```

Send `app-arm64-v8a-release.apk` to the group (that covers essentially every
phone from 2020 onwards; keep the universal `app-release.apk` as a fallback).
Each person installs it once, allowing "install unknown apps" when prompted.
There is no Play Store listing and no auto-update: a new build must be sent
again by hand.

Do tell them one thing: **the account lives on the device**. Reinstalling the
app, or clearing its data, loses the account and its history unless they have
linked Google first.

## 6. Cost guardrails

Stay on Spark. The pilot uses a small fraction of the free tier. The only
realistic way to leave it is a bug that loops writes, and the tracker is
idempotent by design, so a loop would show up as a flat line in the usage
chart rather than a bill. If you ever move to Blaze, set a budget alert first.

## 7. Verifying the security rules

24 checks cover create, join, leave, admin hand-off, cross-member reads and
score forgery. They run against the real `firestore.rules` in the emulator:

```bash
cd test/rules && npm install && cd ../..
PATH=/path/to/jdk21/bin:$PATH firebase emulators:start --only firestore --project sabikou-app &
cd test/rules && npm test
```

The emulator needs Java 21; the project itself only needs Java 17 for the
Android build.

## 8. Reminders

One local notification per day, scheduled on the device. No server, no push.

- The time and on/off switch live in the user profile, and every launch
  re-arms or cancels the alarm to match (`bootstrapProvider`). That is what
  recovers it after a reboot or an app update.
- Two receivers in `AndroidManifest.xml` are required for that recovery —
  removing them silently breaks reminders after the first reboot.
- `res/raw/keep.xml` pins `ic_stat_mark`. Resource shrinking cannot see a
  drawable that is only resolved by name at runtime, and without the pin the
  icon fails in release builds only.

**Xiaomi / Redmi / POCO:** MIUI defers alarms aggressively for apps that are
not in its autostart list. Tell those members to open Settings → Apps →
سابقوا and enable **Autostart** and set battery saver to **No restrictions**.
Signs of the problem: the reminder arrives hours late, or only when the app is
opened.

Check on a connected phone:

```bash
adb shell dumpsys alarm | grep sabikou     # is an alarm armed?
adb shell dumpsys notification | grep sabikou
```

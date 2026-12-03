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

## 9. Shipping an update

Friends install an APK; updates must land **on top of it**, because uninstalling
also deletes their anonymous account and history.

Two things make that possible, and both are already set up:

- **A stable signing key.** `~/keys/sabikou-release.jks`, with its password in
  `android/key.properties` (gitignored). **Back both up somewhere you will still
  have in a year.** If the key is lost, no future build can update an installed
  app — every member would have to uninstall and lose their history.
- **A rising versionCode.** `pubspec.yaml`'s `version: 0.1.0+1` — the number
  after `+` is the versionCode Android compares.

Publish a release:

```bash
./tool/release.sh          # bumps the build number
./tool/release.sh 0.3.0    # sets a new version and bumps the build number
```

It builds the split APKs, creates a GitHub release with them and an
`update.json`, then commits the version bump. The script refuses to run with a
dirty tree or without a signing key.

On next launch every installed copy reads:

```
https://github.com/LegbaaAbderrahmane/sabikou/releases/latest/download/update.json
```

If its `versionCode` is higher than the installed one, the app offers the update
and opens the download link. The check is silent when offline, when the repo is
private, or when there is no release yet.

**One-time note:** the first release-signed build was installed over a
debug-signed one, which Android refuses, so the app was uninstalled once and the
test groups were lost. From here on, updates are in place and keep the data.

## 10. Push notifications

Group pushes go through a **Cloudflare Worker** on the free plan. No billing
account is involved.

The client registers its FCM token under `users/{uid}/devices/{token}` and
writes to the `notifications` outbox for:

- a new challenge or material (admin);
- a weekly habit milestone when a member becomes the third person to complete
  that habit this week (member);
- the evening digest at 20:00 Africa/Algiers, which the Worker builds itself.

All of them use the `group_push_v2` Android channel: high importance, sound and
vibration. The old `group_push` channel is left alone because Android freezes a
channel's settings after creation.

The sender lives in [`server/push-worker`](server/push-worker/README.md):

1. Create a Firebase service-account key (Project settings → Service accounts →
   Generate new private key).
2. `cd server/push-worker && npx wrangler login`
3. `npx wrangler secret put SERVICE_ACCOUNT` and paste the JSON.
4. `npx wrangler deploy`

The cron runs every minute, sends due entries through FCM HTTP v1, and marks them
sent. The digest runs at 20:00 Africa/Algiers; set `DIGEST_HOUR` to another hour
or `-1` to disable it. Habit milestones are rechecked from the week's score
documents before sending, and `push_sent` keeps one message per habit per week.
Before the worker exists, a token can still be tested from Firebase console →
Messaging.

Web push for iPhone needs a VAPID key and an installed PWA; the worker accepts
those tokens already, but the client only registers Android tokens for now.

**Still future work:** server-derived scores and account recovery without
Google.

## 11. Google account linking (recovery)

Today the account lives on one phone: reinstalling creates a new identity and
the history is gone. Linking Google fixes that, and it is a one-time setup.

Linking and recovery are two different paths in the app: `GoogleLink.link()`
upgrades the current anonymous account in place, `GoogleLink.signIn()` replaces
an anonymous session with the existing one — that second path is what makes
«استعد حسابي» work on a new phone.

### Once, in the console

1. **Authentication → Sign-in method → Google → Enable**, pick the project
   support email, Save.
2. **Google Cloud Console → APIs & Services → OAuth consent screen**:
   - User type **External**, app name «سابقوا», support and developer email.
   - Leave scopes at the defaults (`email`, `profile`).
   - Add the friends' Google accounts under **Test users** while in Testing
     (100-user cap), or publish the screen — basic scopes don't need review.
3. **Project settings → Your apps → Android → Add fingerprint**:

   ```
   SHA-1   C2:2C:DB:F0:1B:87:7E:CE:EA:99:06:55:29:CF:48:5D:FF:55:79:0C
   SHA-256 6E:23:E3:A5:9E:96:40:20:31:6C:F3:C2:5C:71:48:7D:AA:C2:BC:31:DE:D4:F2:D4:76:E3:B4:B3:D9:C3:58:A0
   ```

   These belong to `~/keys/sabikou-release.jks`. Re-run
   `keytool -list -v -keystore ~/keys/sabikou-release.jks -alias sabikou`
   if the key ever changes, and add the new fingerprint too.
4. **Download the new `google-services.json`** from that same page and replace
   `android/app/google-services.json`. This step is not optional: the current
   file has **zero** OAuth clients because Google was not enabled when it was
   generated, which is exactly why the button was disabled.
5. **Authentication → Sign-in method → Google → Web SDK configuration** → copy
   the **Web client ID** (`…apps.googleusercontent.com`).
6. Put it in `android/key.properties` (gitignored):

   ```
   googleServerClientId=1234-abc.apps.googleusercontent.com
   ```

7. `./tool/release.sh` now passes it to both builds. Until that line exists the
   Google buttons stay hidden and everything else works as before.

### Then

- **Link**: حسابي → «احفظ حسابك» → choose the account. The card should switch
  to «حسابك مرتبط بجوجل» and the profile keeps its uid.
- **Recover**: uninstall, reinstall, and on the welcome screen tap
  «لديك حساب؟ استعده بجوجل». The account, groups and history come back.

For the web build the hosting domain must be an authorized domain; Firebase
adds `*.web.app` automatically.

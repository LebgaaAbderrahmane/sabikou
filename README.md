# سابقوا — Sabikou

An Arabic, right-to-left habit tracker for friend groups. Everyone ticks their
daily habits once, and each tick counts in every group that tracks that habit.
Groups see a weekly leaderboard that resets on their own start day.

Flutter + Firebase, Android only, on the free Spark plan.

## What works today

- Anonymous sign-in, remembered on the device, no password.
- Create a group with the 12-habit catalog pre-selected, edit any habit
  (name, frequency, weekdays, time of day), or add custom habits.
- Join a group with a 6-character code, up to 10 groups, 30 members each.
- One merged **اليوم** checklist across all groups, deduplicated, with chips
  showing which groups count each habit today.
- Tick and untick, including yesterday while it is in the same week.
- Weekly leaderboard per group with ties sharing a rank, optional hidden
  rankings, member breakdown per habit, and a week picker for past weeks.
- Works offline: Firestore queues writes and syncs when the network returns.
- Daily local reminder, optional Google account link, account deletion.

## Run it

```bash
flutter pub get
flutter run            # needs a device or emulator
```

Firebase is already configured (`lib/firebase_options.dart`,
`android/app/google-services.json`) for the project `sabikou-app`.

## Test

```bash
flutter test
```

24 tests cover the scoring engine (the PRD's 79/29 worked example, late
joiners, mid-week habit changes, week boundaries) and the leaderboard ranking
rules. The scoring engine is the only logic here that can be silently wrong, so
it is tested before anything else.

## Build an APK for the group

```bash
flutter build apk --release
# build/app/outputs/flutter-apk/app-release.apk
```

Smaller, per-device builds:

```bash
flutter build apk --release --split-per-abi
# install arm64-v8a on any phone from the last five years
```

Share the APK with the group and have them allow "install unknown apps". See
[SETUP.md](SETUP.md) for the Firebase console steps that must be done once.

## Structure

```
lib/
  core/         dates (civil-date maths), Arabic copy, theme, config
  domain/       habit + group models, catalog, scoring engine (pure Dart)
  data/         Firestore repositories, tracker (writes), Riverpod providers
  services/     local reminders, Google account linking
  ui/           screens and shared widgets
test/           scoring + ranking tests
docs/spec.md    the product spec (v1.1)
```

## Three decisions worth knowing

**Scores are derived, then mirrored.** `checkins` is the source of truth and
lives only in the owner's private subcollection. After every change the client
recomputes that member's weekly totals from their own check-ins and overwrites
one small score document per group. It never increments, so an offline replay
or an undo cannot double-count. The leaderboard then reads one document per
member.

**Privacy is structural.** Because check-ins are owner-only, no member can read
another member's dates even with a modified client. Cross-member data exists
only as weekly aggregates in `scores`.

**The trade-off of Spark.** With no Cloud Functions, scores are written by the
client and validated only within bounds. Someone determined could inflate their
own points with a modified build. For a pilot among people who know each other
that is acceptable, and moving to Blaze plus one function restores server-side
derivation without changing the schema. See `docs/spec.md` §11.4.

## Cost

At 10 users the app uses roughly 10% of the Firestore free tier: ~6k reads and
~400 writes a day against 50k and 20k.

## Branding

Icon, adaptive/monochrome layers and the native splash are generated from
`assets/branding/`:

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

See [assets/branding/README.md](assets/branding/README.md).

## Updates

Friends install the APK once. New builds install over it and keep their data:

```bash
./tool/release.sh          # bump build number, build, publish a GitHub release
```

The app checks the latest release on launch and offers the update. The signing
key and the versionCode discipline that make in-place updates possible are in
[SETUP.md](SETUP.md) §9.

# Spec v1.1 — سابقوا (Sabikou)

**Status:** implemented. See the "Built" section at the end for where the code differs from the plan.
**Owner:** @Abdou
---

## 1. What changed from v1.0

| v1.0 | v1.1 | Why |
| --- | --- | --- |
| Web PWA / React | Flutter native app (Android-first) | Decision. Firestore offline persistence removes the need for a custom write queue. |
| Supabase + Postgres + RLS | Firebase Auth (anonymous) + Firestore | Decision. Cost of migration: **no Cloud Functions on the free plan**, so score aggregation moves to the client with rule-bounded writes (§11.4). |
| Arabic **and** English | **Arabic only**, RTL, Arabic-Indic digits by default | Decision. Removes LG-1, LG-2, `name_en`. Halves copy work and removes the RTL retrofit risk. |
| Push notifications deferred | **Local (on-device) reminders in MVP**; push still deferred | Push needs a server to send; local reminders are free, serverless, and capture most of the retention value. |
| Frequency stored on `habits` | **Frequency stored per (group, habit)** | v1 blocker: two groups could not configure the same catalog habit differently (e.g. fasting Mon/Thu vs daily). |
| Week start day editable anytime | Change applies **from the next week start** | Editing mid-week silently rewrote the live leaderboard. |
| Admin may leave (undefined) | **Auto-promote the longest-standing member** | Otherwise a group becomes unmanageable forever. |
| Late joiner: max clamped only | **Score *and* max clamped to join date** | Otherwise a joiner could score above their own maximum. |
| RLS "read groups you belong to" | `checkins` readable by **owner only**; aggregates live in a separate, member-readable doc | RLS/rules cannot express "aggregates only"; this was a privacy leak in v1.0. |
| No week history | **Week picker** (view any past week) | Nearly free — scores are stored per week — and it is the payoff for a weekly-reset product. |

Removed from v1.0 scope: avatar emoji picker beyond 6 presets, digit-style toggle, theme toggle (follows system), Hijri date (→ Later), member detail as a separate screen (rendered as an expansion inside the group screen).

---

## 2. Overview

Friends and family tick off daily Islamic habits and see a weekly ranking per group. A check-in belongs to the **person**, not the group; a group only decides which habits count on its leaderboard. One tick counts in every group that tracks that habit today.

**Problem.** The group tracks habits with Messenger polls: one poll = one day = one chat, no scores, no weekly totals, re-voting in every group.

**Product.** A small Arabic, RTL mobile app. Join a group with a 6-character code, see one merged "اليوم" checklist across all groups, and a weekly leaderboard per group that resets on the group's start day.

**Principle.** Friendly racing in good deeds with sincerity protected: simple scores, nothing visible outside the group, and no design that shames.

---

## 3. Goals, non-goals, success metrics

**Pilot goal.** The original friend group replaces the Messenger poll and is still using it in week 4.

**Goals**

- One daily check-in in under 30 seconds.
- Belong to several groups, tick each habit once.
- A weekly leaderboard that needs no explanation.
- Arabic-first RTL, readable on a mid-range Android phone.
- Buildable in ~3 weeks by one developer.

**Non-goals (MVP)**

- Religious rulings, tafsir and fatwas. **Qur'an verses and hadith are now in
  scope** as motivational content: the splash epigraph, and the reminder that a
  group's admin attaches to a habit. Rules for that content:
  - verses and hadith are quoted verbatim, with their reference (surah:ayah, or
    collection and number) shown or recorded alongside;
  - nothing is paraphrased, abridged or attributed without a source;
  - the app motivates, it never rules: no fiqh, no obligation claims, no reward
    promises beyond what the text itself says;
  - every string is checked against a mushaf or a verified collection before a
    release.
- Public profiles, public leaderboards, strangers.
- Email/phone/password signup, payments, ads.
- Server-side logic, push notifications, chat, streaks, weighted points.
- iOS App Store distribution (needs a paid Apple account — see §15).
- Offline *multi-device* reconciliation, web/PWA build.

**Success metrics (4 weeks, ~10 people)** — measured manually at week 2 and week 4 plus local counters (§14.6):

| Metric | Target |
| --- | --- |
| Active ≥ 5 days/week | ≥ 70% |
| Median check-in time | < 30 s |
| Members in a second group | ≥ 50% |
| Still in use at week 4 | yes |
| Prefer it to polls (asked directly) | ≥ 80% |

---

## 4. Personas

| Persona | Needs |
| --- | --- |
| Organizer | Fast setup, sensible defaults, a code to paste into the group chat |
| Consistent member | Quick ticking, a sense of progress |
| Struggling member | No shame, a weekly reset, no "behind" labels |
| Multi-group member | One list, no double ticking |

Assumptions: Android smartphones, Arabic UI, groups of 3–30 people who know each other.

---

## 5. Core concepts

- **Habit key** — stable identity of a habit. Catalog: `qiyam`, `istighfar_fajr`, … Custom: `c_<gid>_<random>`. Keys are what make "tick once, count everywhere" possible.
- **Habit config** — per group: frequency, weekdays, time of day, active window, order. *The same catalog key can have a different frequency in different groups.*
- **Check-in** — `(person, habit key, local date)`. Stored once, regardless of groups.
- **Week** — 7 calendar dates starting on the group's start day, computed from the viewer's local date.
- **Score** — derived count of that person's check-ins in the group's active habits inside the week. Never incremented blindly; recomputed (§11.4).

**Principles**

1. Tick once, count everywhere.
2. Sincerity first — counts, not a diary.
3. Encourage, never shame.
4. Simple by default — one point per habit.
5. The group decides which habits count.
6. The app tracks; it never rules.

---

## 6. Scope

| Capability | MVP | Later |
| --- | --- | --- |
| Join by name, remembered on device | Yes | Google Sign-In recovery link |
| Create group, join by code | Yes | Deep links |
| Catalog habits pre-filled at creation | Yes | Habit marketplace |
| Merged "اليوم" checklist | Yes | — |
| Custom habits per group | Yes | Categories |
| Weekly leaderboard + **week picker** | Yes | Awards |
| Arabic RTL | Yes | — |
| Local daily reminders | Yes | Push (needs Blaze) |
| Offline tick (Firestore cache) | Yes (automatic) | — |
| Weighted points, streaks, prayer times | No | Yes |
| Quran/khatm tracker, team goals, chat | No | Yes |
| iOS build | No | Needs Apple account |

Limits: ≤ 10 groups/person, ≤ 30 members/group, ≤ 20 habit configs/group, ≤ 8 custom habits/group.

---

## 7. Flows

**A — First run.** Open the app → enter display name → land on "اليوم" with an empty-state card: "أنشئ مجموعة أو انضم برمز". Deep links are unavailable (Firebase Dynamic Links is discontinued); sharing = copy the code + share-sheet text.

**B — Join.** Groups tab → "انضم" → 6-char code (case-insensitive, normalises Arabic-Indic digits) → valid: join, open group; invalid: clear inline error.

**C — Create.** Name → week start day (default Saturday) → review the 12 catalog habits (all selected, untick any) → optional custom habits → done screen with the code and a share button.

**D — Daily check-in.** "اليوم" shows the union of today's active habits across all groups, grouped by time of day, deduplicated by key. Tap = tick (optimistic, queued offline). Chips show which groups count it **today**. Ring shows today's points. Tap again = undo.

**E — Leaderboard.** Group card → total, week countdown, ranked list (avatar, name, points, bar). Tap a member → expands to their per-habit weekly counts. Week picker for past weeks. "Settings" only for admins.

**F — Group settings (admin).** Habit configs (add/remove catalog, add/rename/delete custom), week start day (next week only), rankings on/off, member list, code copy/regenerate, remove member.

---

## 8. Habit catalog (v1)

Arabic names as the group already uses them. Product copy adds no rulings or rewards.

| # | الاسم | Frequency (default) | Time |
| --- | --- | --- | --- |
| 1 | قيام الليل | يومي | ليل |
| 2 | الاستغفار بالأسحار | يومي | قبل الفجر |
| 3 | أذكار الاستيقاظ | يومي | الفجر |
| 4 | أذكار الصباح | يومي | صباح |
| 5 | صلاة الضحى | يومي | صباح |
| 6 | الصيام | الاثنين والخميس (قابل للتعديل لكل مجموعة) | اليوم كله |
| 7 | الرواتب | يومي | اليوم كله |
| 8 | الورد القرآني | يومي | أي وقت |
| 9 | أذكار المساء | يومي | مساء |
| 10 | سورة الملك | يومي | ليل |
| 11 | الوضوء قبل النوم | يومي | ليل |
| 12 | أذكار النوم | يومي | ليل |

**Open task:** confirm whether the original poll had options below the fold; if so, append before launch.

---

## 9. Scoring rules

```
Score(u, g, w) = |{ (k, d) : active_g(k, d), d ∈ w, d ≥ joined(u,g), checkin(u, k, d) }|
Max(u, g, w)   = |{ (k, d) : active_g(k, d),        d ∈ w, d ≥ joined(u,g) }|
```

`active_g(k, d)` = the habit key `k` is configured in group `g`, is within its `activeFrom`/`activeTo` window, and its frequency includes date `d`.

**Rules**

1. One point per habit key per active day. Duplicates impossible (check-in is a set).
2. Weekday habits count only on their weekdays.
3. Weekly habits appear on "اليوم" until completed, then show as done for the week; 1 point, dated the day it was ticked.
4. Maximum = active days × active habits, clamped for late joiners and mid-week habit changes.
5. A week is 7 calendar dates from the group's start day. Dates come from the device; weeks never depend on instants, so time zones cannot split a week.
6. Reset is implicit: the leaderboard is always the week containing "today".
7. Sort by points desc; ties share a rank, ordered alphabetically.
8. Hidden rankings: alphabetical, points and bars, no rank numbers.
9. Zero or low scores use the same neutral style. No red, no warnings, no "متأخر".
10. Late joiner: the score starts at their join date, but the maximum is always the whole week. A daily habit is out of 7 and a Mondays-and-Thursdays habit out of 2, for everyone — so the denominator means the same thing on every screen. Ranking uses points, so a partial first week cannot distort it.
11. Habit removed mid-week: takes effect **from the next day**, so today's earned points survive.
12. Week start day changed: takes effect at the **next** start day.
13. Backfill: yesterday only, and only if yesterday is in the **same** week as today. No rewrite of finished weeks.

**Worked example**

| Group | Habits | Weekly max |
| --- | --- | --- |
| Friends | 12 catalog keys, fasting Mon+Thu | 11×7 + 2 = **79** |
| Family | 4 daily + "اتصل بجدتي" weekly | 4×7 + 1 = **29** |

Morning adhkar on Sunday = +1 in both groups from one tap. Fasting on Thursday = +1 in Friends only, and no chip for Family.

---

## 10. Screens (8)

| # | Screen | Contents |
| --- | --- | --- |
| 1 | الترحيب | Name field, "انضم لمجموعة" / "أنشئ مجموعتي" |
| 2 | اليوم (tab) | Date, progress ring, habits by time of day, group chips, large rows |
| 3 | المجموعات (tab) | Group cards: name, members, my rank, my points; create/join |
| 4 | المجموعة | Total, countdown, ranked list, expandable member detail, week picker, Settings (admin) |
| 5 | إنشاء مجموعة | Name, start day, habit selection, custom habit input |
| 6 | الانضمام | 6-char code input, error states |
| 7 | إعدادات المجموعة | Habit configs, start day, rankings, members, code, leave |
| 8 | حسابي (tab) | Name, avatar, reminders, optional Google link, delete account |

**Empty states.** No groups → card on اليوم. No check-ins this week → everyone at zero with one encouraging line. First-ever week → a one-screen explainer of "تسجيلة واحدة تُحسب في كل مجموعاتك".

---

## 11. Architecture

### 11.1 Firestore schema

| Path | Fields | Notes |
| --- | --- | --- |
| `users/{uid}` | displayName, avatar, remindersOn, reminderMinutes, joinedAt{gid: ISO}, createdAt | Owner-only. `joinedAt` is the source of the join-date clamp |
| `users/{uid}/days/{YYYY-MM-DD}` | day (int), habits{key: true}, updatedAt | **Owner-only.** One doc per person-day |
| `groups/{gid}` | name, code, weekStartDay, weekStartPrev, weekStartFrom, rankingsVisible, memberIds[], createdBy, habits{key: config}, createdAt | Read: members. Habit configuration lives here — see §Built |
| `groups/{gid}/members/{uid}` | role, joinedDate, displayName, avatar | Doc id = uid. A name snapshot, so the leaderboard needs no extra read |
| `groups/{gid}/weeks/{YYYY-MM-DD}/scores/{uid}` | total, max, perHabit{}, updatedAt | Owner-writable, member-readable. Always written with **absolute** values |
| `groupCodes/{CODE}` | gid | `get` allowed, `list` denied |
| *(none)* | the catalog lives in `lib/domain/catalog.dart` | No collection, no seed step, available offline |

One check-in document per person-day (a small map of habit keys) rather than one per tick: 1 write per tap-day instead of N, and it reloads the whole "اليوم" state in a single read.

### 11.2 Why scores are stored *and* derived

v1.0 computed scores in a Postgres function. On Spark there is no server, and rules cannot aggregate. So:

- `checkins` stays the single source of truth, owner-only.
- After every change, the client **recomputes from its own check-ins** (`total`, `perHabit`) and **overwrites** `scores/{uid}` with absolute values for each group that tracks the habit.
- Absolute overwrite, never `increment` — replays after an offline reconnect cannot double-count.
- Recompute is idempotent, so an undo, a backfill and a re-login all converge.
- A week's score doc is written whenever its owner ticks; past weeks remain readable for the week picker.

**Cost:** ~60 reads per session, ~600 reads/user/day ⇒ ~6k/day for 10 users against a 50k allowance. Writes ~400/day against 20k.

### 11.3 Client stack

Flutter (stable), Material 3, `flutter_riverpod`, `go_router`, `firebase_core` / `firebase_auth` / `cloud_firestore`, `flutter_local_notifications`, `intl`, `timezone`. Fonts **bundled** (IBM Plex Sans Arabic, `fonts/`), not fetched at runtime via `google_fonts`, so the first launch works offline.

### 11.4 Security reality (read this before launch)

Rules can enforce: ownership of `checkins`; membership for reads; admin for group writes; `scores` writable only by their own uid; habit keys restricted to the group's configured keys via `get()`; `total` bounded to `0..140` and `perHabit` values to `0..7`.

Rules **cannot** enforce: that a `total` equals the sum of its `perHabit` values, real membership counts, or that a tick happened on an active day. **A determined member could inflate their own score with a modified client.** For a 10-person pilot of people who know each other, this is an accepted, documented risk — and it is the price of zero billing. Moving to Blaze ($0 at this traffic) + one Cloud Function restores pure server-side derivation without changing the schema.

Also rules cannot rate-limit join attempts. Mitigation: codes are never listable (`groupCodes` is a direct document read), and 6 chars from a 32-symbol alphabet gives ~1e9 combinations.

### 11.5 Offline

Firestore mobile persistence is on by default: ticks are written locally, the UI updates immediately, and the sync happens when the network returns. The recompute listener runs on cached snapshots too, so the score doc is correct by the time it flushes. No custom outbox is needed (this replaces the v1.0 blocker).

### 11.6 Account recovery

Anonymous auth has **no credential to restore** on a new device or after uninstalling; history is lost permanently. Mitigations, in order:

1. One-screen warning shown once, in Arabic, at first check-in.
2. **Optional** "اربط حسابك بجوجل" in حسابي → `linkWithCredential` upgrades the anonymous account in place. Free, no functions, no schema change. Strongly recommended before the pilot.

---

## 12. Design

**Direction.** Calm, modern, warm. Generous space, soft cards, one deep green accent. Arabic is the primary language, not a translation.

| Element | Value |
| --- | --- |
| Primary | Deep emerald `#0F6B5C` |
| Accent | Soft gold `#C9A24B` (milestones, "أكثر تقدماً" only) |
| Light bg / surface | `#F7F5EF` / white, 20 px radius, soft shadow |
| Dark bg / surface | `#0B1512` / `#132420` |
| Type | IBM Plex Sans Arabic, 16 px minimum body, 1.6 line height |
| Motion | 150–250 ms tick + ring fill; respect reduce-motion |
| Icons | Outline only, no figures or faces |

**RTL.** Flutter's `Directionality` handles layout; use `EdgeInsetsDirectional`, `AlignmentDirectional`, `start`/`end` — never `left`/`right`. Mirror back arrows and chevrons; never mirror numerals, checkmarks or the logo.

**Accessibility.** 4.5:1 contrast; 48×48 tap targets with the whole row tappable; checked state = icon + filled shape (not colour alone); text scale 200% without clipping; Semantics label per row: habit name + state + counting groups.

**Tone.** "أحسنت", "بسم الله، ابدأ يومك". No guilt, no missed-day counts, no "أنت متأخر".

---

## 13. Milestones

| # | Deliverable | Days |
| --- | --- | --- |
| M0 | Firebase project, anonymous auth, schema + rules + catalog seed; pure-Dart scoring engine with **unit tests** covering 79/29, mid-week join, mid-week habit removal, week-start change, weekly habit, backfill window | 2–3 |
| M1 | Arabic shell, theme, RTL; welcome → create group → اليوم → tick/undo → leaderboard | 3–4 |
| M2 | Join by code, multi-group merge with chips, week picker, member expansion, settings, custom habits, leave/delete | 4–5 |
| M3 | Local reminders, onboarding explainer, empty states, a11y pass, APK signing + install guide, pilot handoff | 3–4 |

Total ≈ 12–16 focused days. The only logic that can be silently wrong is the scoring engine, so it is tested before any screen exists.

---

## 14. Open items

1. **Platform** — Android-only carrier for the pilot (APK sideload, free) or iOS too (Apple Developer Program, $99/yr, otherwise impossible)? Affects M3 only.
2. **Billing** — strictly Spark (client-trusted scores, no push ever) or Blaze with a low spend cap ($0 at this traffic, server-derived scores + real push)?
3. **Google link** — include the optional account link in MVP?
4. **Reminders** — confirm local daily reminders are in MVP.
5. **Digits** — Arabic-Indic `١٢٣` by default, or Western `123`? (One-line change, but pick before the pilot sees it.)
6. **Catalog** — final list confirmed from the poll screenshot?
7. **Measurement** — accept manual/qualitative metric collection (§3) rather than analytics?

---

## 15. Risks

| Risk | Impact | Mitigation |
| --- | --- | --- |
| Member uninstalls / clears data | Loses identity and history permanently | Google link (§11.6) + first-run warning |
| Client-trusted scores | One member could cheat | Accepted for pilot; bounded by rules; Blaze fixes it |
| Long merged Today list | Breaks the 30-second goal | Cap custom habits at 8; render only today's active habits |
| Weekly reset with no memory | No payoff moment, churn at week 2 | Week picker in MVP |
| Reminder fatigue | Users mute and forget | Default off; one reminder/day; quiet hours |
| Admin goes silent | Group unmanageable | Auto-promote longest-standing member |
| iOS requested mid-pilot | $99 + signing + 2 days | Decide before M3 |

---

## Built: where the code differs from the plan

These are deliberate, and each one removes a way the app could have been wrong.

1. **Habit configs live on the group document**, not in a `habits` subcollection. The Today screen then needs one read per group instead of two, an admin edit touches a single dotted path (`habits.<key>.field`) so it cannot clobber a concurrent join, and rules can validate the whole configuration at once. Cost: the group document is rewritten on any config change — irrelevant at 30 members and 20 habits.
2. **Check-ins are `users/{uid}/days/{date}`**, not a top-level `checkins` collection. This makes "read only your own" a path rule rather than a field rule, and it lets the Today screen restore a full day with one document instead of one per habit. A week is one range query on `day`.
3. **The catalog is compiled in** (`lib/domain/catalog.dart`). No seed step, no reads, works on first launch offline. Adding a habit to the built-in list requires an app update, which is acceptable for a fixed pilot.
4. **Score documents also store `max`.** A member's maximum depends on their join date, so it differs per member. Storing it means past weeks are not recalculated against today's habit configuration. The leaderboard falls back to computing `max` locally when a score document is missing, so a member who never ticked still shows a correct bar.
5. **Week-start changes are parked**, via `weekStartPrev` + `weekStartFrom`. The effective start day is `weekStartFrom > today ? weekStartPrev : weekStartDay`. Changing it mid-week would otherwise move every check-in into a different week key and blank the current leaderboard.
6. **Admin hand-off is implemented.** When an admin leaves or is removed, the longest-standing remaining member is promoted. Without this a group becomes unmanageable forever.
7. **The last member leaving deletes the group and its join code**, so no orphaned group can be left behind.
8. **No ServerTimestamp for check-ins.** `updatedAt` uses the device clock because offline writes must not wait for a server round trip; the score write is in the same batch, so a member can never see a tick whose score is missing.
9. **Google linking is build-time configured** (`--dart-define=GOOGLE_SERVER_CLIENT_ID=...`). The button stays disabled with a notice until it is provided, instead of failing with an opaque error.
10. **Reminders are local and inexact.** `AndroidScheduleMode.inexactAllowWhileIdle` avoids the exact-alarm permission; a reminder may land a few minutes late, which is the right trade for a habit nudge.
11. **Milestones M0–M3 are complete**, including the week picker. The member breakdown is an expansion inside the group screen rather than a separate route.

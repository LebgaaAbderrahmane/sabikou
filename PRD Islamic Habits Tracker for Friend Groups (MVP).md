# PRD: Islamic Habits Tracker for Friend Groups (MVP)

Nov 26, 2026 · @Abdou

## 1. Overview

This app lets friends, family and other small groups tick off daily Islamic habits and compete in good deeds, with each check-in counted once and shown in every group the person belongs to.

**The problem.** The group currently tracks habits with Messenger polls (for example, "Follow-up of Thursday's tasks"). Each poll covers one day in one chat, has no scores or weekly totals, and forces people to vote again in every group they are in.

**The product.** A lightweight, mobile-first web app (installable as a PWA) in Arabic and English. A person joins groups with a code, sees one "Today" checklist that merges the habits of all their groups, and sees a weekly leaderboard per group. Every group starts with a ready-made set of habits and can add its own.

**The principle.** Friendly racing in good deeds (*fastabiqu al-khayrat*) with sincerity (*ikhlas*) protected: scores are simple, nothing is public beyond the group, and the design never shames anyone.

## 2. Goals, non-goals and success metrics

The MVP succeeds if the original friend group switches from Messenger polls to the app and keeps using it for at least four weeks.

**Goals**

- Replace the daily Messenger poll with a faster check-in (under 30 seconds a day).
- Let one person belong to several groups and tick each habit only once.
- Give every group a weekly leaderboard that is easy to understand.
- Work well in Arabic (right-to-left) and English on any phone browser.
- Be simple enough to build and launch in a few weeks by one developer.

**Non-goals for the MVP**

- Religious rulings, Quran text, hadith content or fatwas of any kind.
- Public profiles, public leaderboards or finding strangers to compete with.
- Passwords, email or phone sign-up, payments, ads.
- Prayer times, notifications, chat, streaks and weighted points (see roadmap).

**Success metrics (first 4 weeks, pilot group of about 10 people)**

| Metric | Target |
| --- | --- |
| Pilot users active at least 5 days a week | 70% or more |
| Median time to complete a daily check-in | under 30 seconds |
| Users who join a second group | 50% or more |
| Pilot group still using it in week 4 | yes |
| Friends who say they prefer it to Messenger polls | 80% or more |

## 3. Users and personas

The app is for Muslim friends and relatives who already encourage each other in worship and want a shared, low-effort way to do it.

| Persona | Who they are | What they need |
| --- | --- | --- |
| The organizer | Starts the group, picks the habits, invites others | Fast group setup, sensible defaults, a code to share |
| The consistent member | Does most habits daily | Quick ticking, a sense of progress, friendly recognition |
| The struggling member | Misses days, may feel discouraged | No shame, a weekly reset, encouragement instead of rankings that punish |
| The multi-group member | In a friends group and a family group | One checklist, no double ticking, control over what each group sees |

**Assumptions about users**

- They use a smartphone, mostly in Arabic, some in English.
- They already know the habits, so the app never teaches or rules on them.
- Groups are small (3 to 30 people) and know each other.

## 4. Core concepts and product principles

The central rule is that a check-in belongs to the person, not to the group, and groups only choose which habits count on their leaderboard.

**Key concepts**

- **Habit:** one thing a person can do each day or week, such as morning adhkar. Habits come from a built-in catalog or are custom to one group.
- **Catalog habit:** a built-in habit shared by every group. One tick counts everywhere that group tracks it.
- **Custom habit:** a habit created inside one group (for example, "Call grandma on Friday"). It is ticked inside that group only.
- **Group:** a set of members, a list of tracked habits, a join code and a week start day.
- **Check-in:** a record of *person + habit + date*. It is saved once, whatever the number of groups.
- **Week:** a seven-day window starting on the group's chosen day. Scores reset when a new week starts.

**Product principles**

1. **Tick once, count everywhere.** Never ask the same question twice.
2. **Sincerity first.** Show points and counts, not a public record of every deed. Members see completion totals per habit, not who prayed what at what time.
3. **Encourage, never shame.** No "you missed" lists. Nudges are private and friendly.
4. **Simple by default.** One point per habit, no accounts, no settings to learn.
5. **The group decides.** Habits, week start day and whether rankings are shown are group choices.
6. **No religious rulings.** The app tracks; it never tells anyone what is required.

## 5. MVP scope

The MVP has seven capabilities, and everything else waits until the pilot group has used it for two weeks.

| Capability | In MVP | Later |
| --- | --- | --- |
| Join with a name only (no password), remembered on the device | Yes | PIN or recovery link |
| Create a group and join with a code | Yes | Invite links, admin roles |
| Habits pre-filled from a built-in catalog at group creation | Yes | Habit marketplace |
| One combined "Today" checklist across all groups | Yes | Reminders |
| Custom habits per group | Yes | Habit categories |
| Weekly leaderboard per group, resets on the group's week start day | Yes | Weekly history, awards |
| Arabic (RTL) and English interface | Yes | More languages |
| Weighted points, streaks | No | Yes |
| Prayer times, push notifications | No | Yes |
| Quran progress tracker, group khatm goal | No | Yes |
| Team goals, chat, dua requests | No | Yes |

## 6. User flows

Every flow should take a new user from opening the link to their first check-in in under one minute.

**Flow A: first visit and joining a group**

1. The person opens the link from a friend (or enters a code on the welcome screen).
2. They type a display name and choose a language (Arabic or English).
3. They enter the group code. If it is valid, they join and land on "Today".
4. The device remembers them; next visits skip steps 1 to 3.

**Flow B: daily check-in**

1. The person opens "Today" and sees habits from all their groups, merged, with no duplicates.
2. They tap a habit to tick it. The tick is instant and saved as *person + habit + date*.
3. A small badge under each habit shows which groups count it (for example, "Friends, Family").
4. The progress ring updates and shows points earned today and this week.
5. Tapping a tick again undoes it (allowed until the day ends).

**Flow C: creating a group**

1. From the Groups tab, tap "Create group".
2. Enter a group name and choose the week start day (default Saturday).
3. Review the default habits (all ticked) and untick any the group does not want.
4. Optionally add custom habits.
5. The app shows a join code and a share button; the creator is the first member and the admin.

**Flow D: viewing a leaderboard**

1. Open the Groups tab and tap a group.
2. See this week's ranking: avatar, name, points and a bar showing progress against the group's maximum.
3. Tap a member to see only their per-habit completion counts for the week, never a day-by-day record.
4. See the group's habit list and a short note on when the week resets.

**Flow E: group settings (admin)**

1. Open the group, then Settings.
2. Add or remove habits, change the week start day, show or hide rankings, and copy the code.
3. Removing a habit hides it from that group's scoring; past check-ins are kept.

## 7. Functional requirements

All requirements below are required for the MVP unless marked otherwise, and each has a testable acceptance criterion.

### 7.1 Identity

| ID | Requirement | Acceptance criteria |
| --- | --- | --- |
| ID-1 | A user joins by entering a display name (2 to 30 characters). No email, phone or password. | Name accepted; user lands on the next screen within 1 second. |
| ID-2 | The app creates an anonymous user ID and stores it on the device so the user stays signed in. | Closing and reopening the app keeps the user and their groups. |
| ID-3 | A user can change their display name and language in Profile. | New name shows in all groups immediately. |
| ID-4 | A user can pick an avatar color or emoji (no photo uploads). | Choice is saved and shown on leaderboards. |
| ID-5 | A user can delete their account and all their check-ins. | After confirmation, all data is removed within 24 hours. |

### 7.2 Groups

| ID | Requirement | Acceptance criteria |
| --- | --- | --- |
| GR-1 | A user can create a group with a name (2 to 40 characters) and a week start day. | Group is created with a unique 6-character join code. |
| GR-2 | A user can join a group by entering its code (case-insensitive). | Valid code adds the user; invalid code shows a clear error. |
| GR-3 | A user can belong to up to 10 groups. | The 11th join attempt shows a friendly limit message. |
| GR-4 | The creator is the group admin and can change settings, remove members and regenerate the code. | Non-admins do not see these controls. |
| GR-5 | A user can leave a group at any time; their check-ins remain theirs. | After leaving, the group no longer shows them; other groups are unaffected. |
| GR-6 | A group has a maximum of 30 members. | The 31st join attempt shows a friendly limit message. |
| GR-7 | The admin can choose to show or hide rankings (show points only, or ranks and points). | Setting applies to all members instantly. |

### 7.3 Habits

| ID | Requirement | Acceptance criteria |
| --- | --- | --- |
| HB-1 | A built-in catalog of habits exists (see section 8), each with an Arabic and an English name. | All catalog habits render in both languages. |
| HB-2 | When a group is created, the default catalog habits are pre-selected and the creator can untick any. | Group starts with exactly the chosen habits. |
| HB-3 | The admin can add or remove catalog habits after creation. | Removed habit stops counting in that group from that moment; past weeks are unchanged. |
| HB-4 | The admin can add custom habits (name up to 40 characters, daily or weekly). | Custom habit shows only in that group and is ticked inside that group. |
| HB-5 | Each habit has a frequency: daily, weekly, or specific weekdays (for example Monday and Thursday fasting). | A habit appears on Today only on its active days. |
| HB-6 | A group can track at most 20 habits. | The 21st add attempt shows a friendly limit message. |

### 7.4 Today and check-ins

| ID | Requirement | Acceptance criteria |
| --- | --- | --- |
| CK-1 | The Today screen merges the active habits of all the user's groups into one deduplicated list. | A catalog habit tracked by three groups appears once. |
| CK-2 | Each catalog habit shows chips for the groups that count it. | Chips match the groups' current habit lists. |
| CK-3 | Ticking a catalog habit creates one check-in (*user + habit + date*) that counts in every group tracking it. | One tick raises the score in all relevant groups. |
| CK-4 | Ticking a custom habit counts only in its own group. | Other groups' scores do not change. |
| CK-5 | A tick can be undone on the same day. | Unticking removes the check-in and lowers scores. |
| CK-6 | The "day" for check-ins uses the user's local time, and the day ends at midnight (a Fajr-based day can come later). | A tick at 11:50 PM counts for that date. |
| CK-7 | A user can tick or untick yesterday's habits (one day of backfill only). | Backfilled ticks count in the correct week. |

### 7.5 Scoring and leaderboard

| ID | Requirement | Acceptance criteria |
| --- | --- | --- |
| LB-1 | Each ticked habit earns 1 point for that group's score, once per habit per day (see section 9). | Scores match the formula in section 9. |
| LB-2 | Each group has a weekly leaderboard that starts on the group's week start day. | Leaderboard resets at 00:00 local time on that day. |
| LB-3 | The leaderboard shows avatar, name, points, and a progress bar against the maximum possible points. | Matches the design on the Group screen. |
| LB-4 | Tapping a member shows weekly completion counts per habit, never daily timing or notes. | No per-day detail is exposed to other members. |
| LB-5 | A group-wide total (all members' points this week) is shown above the ranking. | Total equals the sum of member scores. |

### 7.6 Language and display

| ID | Requirement | Acceptance criteria |
| --- | --- | --- |
| LG-1 | The app is fully available in Arabic (right-to-left) and English (left-to-right). | All strings translated; layout mirrors correctly. |
| LG-2 | Language is chosen on first visit and can be changed in Profile. | Switch applies without reloading. |
| LG-3 | Numbers display in the user's language (Arabic-Indic or Western digits, a setting). | Setting persists. |
| LG-4 | The app supports light and dark mode following the device setting. | Both modes pass contrast checks. |

## 8. Default habit catalog

The catalog has 12 habits taken from the group's current Messenger poll, listed in the order they appear through the day, and every new group starts with all of them selected.

| # | Arabic | English | Frequency | Time of day |
| --- | --- | --- | --- | --- |
| 1 | قيام الليل | Qiyam al-layl (night prayer) | Daily | Night |
| 2 | الاستغفار بالأسحار | Istighfar before Fajr | Daily | Pre-dawn |
| 3 | أذكار الاستيقاظ | Waking-up adhkar | Daily | Dawn |
| 4 | أذكار الصباح | Morning adhkar | Daily | Morning |
| 5 | صلاة الضحى | Duha prayer | Daily | Morning |
| 6 | الصيام | Fasting | Mondays and Thursdays (editable) | All day |
| 7 | الرواتب | Rawatib (regular sunnah prayers) | Daily | All day |
| 8 | الورد القرآني | Daily Quran wird | Daily | Any time |
| 9 | أذكار المساء | Evening adhkar | Daily | Evening |
| 10 | سورة الملك | Surat Al-Mulk | Daily | Night |
| 11 | الوضوء قبل النوم | Wudu before sleep | Daily | Night |
| 12 | أذكار النوم | Sleep adhkar | Daily | Night |

**Notes**

- The poll screenshot shows 12 options and may continue below the visible area; any extra habits from the poll should be added to this table before launch.
- Names are shown exactly as the group uses them. Product copy never adds rulings, rewards or claims about any habit.
- The Today screen groups habits by time of day so the list follows the person's day.
- Later catalog additions can include the White Days fasting, Friday habits (Surat Al-Kahf, salawat) and Ramadan-only habits.

## 9. Scoring, weekly cycle and leaderboard rules

Each completed habit on each day is worth exactly 1 point, and a person's weekly score in a group counts only the habits that group tracks.

```latex
\text{Score}(u, g, w) = \left| \{ (h, d) : h \in H_g,\ d \in w,\ \text{checkin}(u, h, d) \} \right|
```

Here *u* is the user, *g* the group, *w* the week, and *H\_g* the group's tracked habits.

**Rules**

1. **One point per habit per active day.** Ticking the same habit twice on a day gives one point.
2. **Weekday habits count only on their days.** Fasting set to Mondays and Thursdays is worth up to 2 points a week.
3. **Weekly habits count once per week.** A custom weekly habit is worth 1 point.
4. **Maximum points** for a week = the sum of active days across the group's habits. The progress bar shows points divided by this maximum.
5. **Weeks run on dates, not instants.** A week is seven consecutive calendar dates starting on the group's start day (default Saturday). A check-in belongs to the date on the user's own device, so time zones never split a week.
6. **Reset.** Scores start from zero on the start day; the previous week's total is not carried over.
7. **Ranking.** Sort by points, highest first. Ties share the same rank and are shown alphabetically.
8. **Hidden rankings.** If the admin hides rankings, members appear alphabetically with their points and progress bars, and no rank numbers.
9. **Tone.** Members with low or zero points are shown in the same neutral style as everyone else, with no red, warnings or "behind" labels.
10. **Late joiners.** A new member's maximum for the first week is counted from their join date, so they are not at a disadvantage.

**Worked example**

| Group | Habits tracked | Weekly maximum |
| --- | --- | --- |
| Friends | All 12 catalog habits (fasting Mon and Thu) | 11 × 7 + 2 = 79 |
| Family | Morning adhkar, evening adhkar, Duha, Quran wird, plus custom "Call grandma" (weekly) | 4 × 7 + 1 = 29 |

If Amina ticks morning adhkar on Sunday, she earns +1 in Friends and +1 in Family from a single tick. If she ticks fasting on Thursday, she earns +1 in Friends only, because Family does not track it.

## 10. Screens and navigation

The app has three bottom tabs (Today, Groups, Profile) and nine screens in total, all designed for a phone held in one hand.

| Screen | Purpose | Key elements |
| --- | --- | --- |
| 1. Welcome | First visit: name, language, optional group code | Logo, name field, language switch (AR/EN), "Join a group" and "Start my own" buttons |
| 2. Today (tab) | Daily check-in across all groups | Date (Gregorian and Hijri), progress ring with points today, habits grouped by time of day, group chips on each habit, large tap targets |
| 3. Groups (tab) | List of the user's groups | Group cards with name, member count, user's rank and points, "Create" and "Join" buttons |
| 4. Group detail | Weekly leaderboard | Group total, week countdown, ranked list with progress bars, last-week note, Settings button for the admin |
| 5. Member detail | Weekly counts for one member | Per-habit counts for the week, no day-by-day view |
| 6. Create group | Make a new group | Name, week start day, habit selection (all pre-ticked), custom habit input |
| 7. Join group | Enter a code | 6-character code input, clear error states |
| 8. Group settings (admin) | Manage the group | Habits list, week start day, rankings on/off, member list, code with copy and share, leave group |
| 9. Profile (tab) | Personal settings | Name, avatar color or emoji, language, digit style, theme, delete account |

**Empty states**

- No groups yet: a friendly card on Today with "Create a group or join one with a code".
- No check-ins yet this week: leaderboard shows everyone at zero with a short encouraging line.

**Navigation rules**

- The Today tab is the default landing screen after the first visit.
- Back gestures always return to the previous screen; creating or joining a group ends on that group's detail screen.
- Tab order and chevrons mirror automatically in Arabic.

## 11. Design requirements

The look should be modern, calm and warm: generous space, soft rounded cards, and one deep green accent, with Arabic treated as the primary language rather than a translation.

**Visual direction**

| Element | Direction |
| --- | --- |
| Mood | Calm, modern, friendly; no heavy ornament, a very subtle geometric pattern allowed on the welcome screen only |
| Primary color | Deep emerald (about #0F6B5C) for actions, progress and active states |
| Accent | Soft gold (about #C9A24B) for milestones and the "most progress" highlight |
| Background | Warm off-white (about #F7F5EF) in light mode; deep green-black (about #0B1512) in dark mode |
| Surfaces | White cards with 20 px radius and a very soft shadow; dark cards in dark mode |
| Typography | An Arabic-first sans such as IBM Plex Sans Arabic or Tajawal, paired with Inter for Latin text; 16 px minimum body size |
| Iconography | Simple outline icons; no human figures or faces |
| Motion | Short (150 to 250 ms) tick animation and a ring fill; respect "reduce motion" |

**RTL and language**

- Build with logical CSS properties (start and end, not left and right) so one layout serves both directions.
- Mirror directional icons (back arrow, chevrons) but never numerals, logos or checkmarks.
- Use the device's locale for number format, with a setting to switch digit style.
- Allow 30% extra width for English strings in buttons and chips.

**Accessibility**

- Text contrast of at least 4.5:1 in light and dark mode.
- Tap targets of at least 48 × 48 px; the whole habit row is tappable.
- State is never shown by color alone: ticked habits also show a check icon and a filled shape.
- Support system text scaling up to 200% without clipping.
- Screen reader labels announce habit name, state and the groups counting it.

**Tone of voice**

- Short and warm, in the language of the person: "Well done", "Bismillah, start today".
- No guilt language, no counting of missed days, no comparison text such as "you are behind".

## 12. Data model and technical architecture

The MVP needs six small tables, one hosted database with anonymous sign-in, and a static front end that installs as a PWA.

### Data model

| Table | Main fields | Notes |
| --- | --- | --- |
| users | id (anonymous UUID), display\_name, avatar, language, digit\_style, created\_at | No email or phone stored |
| groups | id, name, code (6 characters, unique), week\_start\_day (0 to 6), rankings\_visible, created\_at | The code is the only secret needed to join |
| memberships | user\_id, group\_id, role (admin or member), joined\_at | One row per person per group; unique pair |
| habits | id, key, name\_ar, name\_en, frequency (daily, weekdays or weekly), weekdays, time\_of\_day, group\_id | group\_id is empty for catalog habits and set for custom habits |
| group\_habits | group\_id, habit\_id, active\_from, active\_to | Removing a habit sets active\_to, so past weeks keep their scores |
| checkins | user\_id, habit\_id, date (YYYY-MM-DD, user's local date), created\_at | Unique on user, habit and date; belongs to the person, not to a group |

The weekly score for one user in one group is a count of that user's check-ins whose habit is in the group's active habits and whose date falls inside the week. It is computed in one database function (`weekly_scores(group_id, week_start)`) and not stored, so it can never go out of sync.

### Recommended stack

| Layer | Choice | Why |
| --- | --- | --- |
| Front end | PWA built with React or Svelte, CSS logical properties, JSON translation files | One codebase for every phone; installable from the browser with no app store |
| Backend | Supabase (Postgres, anonymous sign-in, row-level security, realtime) | Leaderboards are relational counts, which suit SQL better than a document store; free tier is enough for a pilot |
| Hosting | Static hosting such as Cloudflare Pages, Netlify or Vercel | Free, fast, HTTPS by default |
| Dates | Browser `Intl` with the islamic-umalqura calendar for the Hijri date shown on Today | No extra library or API |
| Alternative | Firebase (Firestore and anonymous auth) | Acceptable if the developer knows it better; leaderboards then need counters or a Cloud Function |

### Privacy and security

- **Row-level security:** a user can write only their own check-ins, read only groups they belong to, and change group settings only as admin.
- **Aggregates only:** other members receive weekly per-habit counts, never individual dates or times.
- **Data minimization:** no email, phone, location, photos or analytics that identify individuals.
- **Join codes:** 6 characters from an unambiguous alphabet, rate-limited, and the admin can regenerate them.
- **Deletion:** deleting an account removes the user, memberships and check-ins.

### Architecture

The browser talks directly to the hosted database through its client library, and the database enforces every permission.

&#91;embedded content: architecture · hosting, phone, database\]

Static hosting only delivers the app files; every check-in and score goes through the database, where row-level security applies.

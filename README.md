# 🎂 WISH FINDER

**Birthdays · Wishes · Friends · Gifts · Memories**

WISH FINDER is a social birthday app built with Flutter and Firebase. People add friends, never forget a birthday, send birthday wishes and gifts, chat, post stories, play small games, earn Coins and climb the rankings.

> **Status:** in active development. The code has been written and reviewed in rounds, but not every part has been tested on real devices yet. Read [Known limitations](#known-limitations) and the [Pre-launch checklist](#pre-launch-checklist) before a public release.

---

## Table of contents

1. [Features](#features)
2. [Rules of the app (ages, limits, safety)](#rules-of-the-app-ages-limits-safety)
3. [Tech stack](#tech-stack)
4. [Project structure](#project-structure)
5. [Getting started](#getting-started)
6. [Firebase setup](#firebase-setup)
7. [Firestore data model](#firestore-data-model)
8. [Security rules](#security-rules)
9. [Building and releasing](#building-and-releasing)
10. [Admin guide](#admin-guide)
11. [Testing checklist](#testing-checklist)
12. [Troubleshooting](#troubleshooting)
13. [Known limitations](#known-limitations)
14. [Pre-launch checklist](#pre-launch-checklist)
15. [Roadmap](#roadmap)
16. [Contributing](#contributing)
17. [License and contact](#license-and-contact)

---

## Features

### Birthdays and wishes
- **Birthday Wish:** sent only on the person's birthday (judged by *their* country's date). No friendship needed. Worth +100 Wishes.
- **Custom Wish:** a personal message for any occasion, free, up to two per person per day, +10 Wishes each. Ready-made suggestions for graduation, anniversary, new job, new baby and more.
- **Automated wishes:** schedule a wish for a friend. It is stamped 12:00 AM in their country time and delivered when the sender's or receiver's app is open that day.
- **Message length:** wishes and admin messages can be up to 1000 characters.
- **Calendar:** month grid and upcoming list with friends' birthdays, your own events (repeat every year) and fixed-date world celebrations (for example Women's Day, Men's Day, Earth Day, Christmas). No country-specific holidays and no moving dates.
- **Reminders** and **Age Calculator**.
- **Birthday Memories:** a shareable picture card of the wishes and gifts you received on your birthday, plus a "say thank you" button.
- **Friendversary cards:** "You and Rahul have been friends for 1 year" as a shareable card (for friendships made after the feature was added).

### Social
- **Friends:** requests, accept / reject / cancel, remove, block, report.
- **Chat:** friends-only text chat (adults only), emojis, delete for me / delete for everyone (48 h), report a message.
- **Stories:** photo or text stories for 24 hours, friends only, mentions and reactions.
- **Wish Rooms:** public and private group rooms with a 5-digit room number (adults only).
- **Online status:** green dot for friends (can be switched off).
- **Search and Explore:** find people by username or User ID; Explore shows who has a birthday today and tomorrow.
- **Friend suggestions** and **Invite & Earn** (an 8-character invite code, 200 Coins for both people).
- **QR code:** show your QR code and scan a friend's to open their profile (18+ only).
- **Lock my profile:** a private 5-letter key. People who search your username or User ID must type it before your profile opens. Friends and admins never need it.
- **Welcome tour** for new accounts.

### Games
- **Tic-Tac-Toe** and **Memory Match** (35 cards with a joker) between two friends. A win earns 100 Coins (up to 3 rewarded wins per friend per day).

### Coins, rewards and progress
- **Mailbox:** every reward arrives as a letter with a fixed id and is claimed once.
- **Daily Tasks (6, or 5 under 18):** login, Custom Wish, Birthday Wish, Gift, chat, friend request. Reset at 00:00 in the player's country.
- **Bonus Spin:** finishing every daily task unlocks one spin of a wheel per day. Prizes and chances: 50 (25%), 100 (20%), 150 (20%), 200 (10%), 250 (10%), 500 (10%), 1000 (5%).
- **Wish Gallery:** Showcase, Milestones, Gifts, Streak and History tabs, with Coin rewards for milestones.
- **Season ranking:** resets every month; the top 1000 receive Coins and the top 100 a badge. Ties are broken by who reached the number first.
- **Career ranking:** the current top 5 get a shining profile (Diamond, Platinum, Gold, Silver, Bronze) while they stay in the top 5.
- **Login streak** with Streak Freeze items.
- **Shop (Coins only):** Streak Savers, Boosters (Task Pass, Story Boost), chat bubbles, chat backgrounds, emoji packs, card themes, avatar frames, name styles and name tags. A real-money section is shown as *locked / coming soon*.

### Profile
- Name, bio, hobbies, languages, place, marital status, social links, banner, avatar (emoji or phone photo), country-based clock, Showcase of badges, Wishlist (friends can mark "I'll get this" without the owner seeing who).
- **Blue Tick** verification (the request page says the feature is not available yet).

### Settings and help
Theme (light only for now), audio (music and game songs), privacy switches, Controls and Limits (Under 18 limits, Lock my profile, Blocked users), Report a Problem with support tickets and replies, Request For Verification, Help & FAQ, Contact Support, About, Updates, Copyright, email and password, device management, delete account.

### Moderation and safety
- Word filter that stars bad words in wishes, chat and stories (leet spellings, separators, hate symbols), and the worst words are also rejected by the database rules.
- Report a user, a story or a message; the admin reviews them.
- Admin tools: suspend or disable accounts with a reason, appeals, send Coins gifts and messages.
- Suspended and disabled accounts cannot send content (enforced by the rules as well as the app).

---

## Rules of the app (ages, limits, safety)

| Item | Value |
|---|---|
| Minimum age to sign up | 15 |
| Adult age | 18 |
| Season ends | last day of the month, 10:00 UTC (same moment worldwide) |
| Daily reset | 00:00 in the player's country |
| Story life | 24 hours (48 with a Story Boost) |
| Delete for everyone | own messages, within 48 hours |

**Accounts under 18** can use wishes, gifts, games, friends and stories, but have these limits until their 18th birthday:
- no free-text chat and no Wish Rooms
- emoji avatar only (no phone photo or banner)
- text and colour stories only
- no social links, website, place or marital status
- no QR code (cannot show or scan one)
- found in search only by the full username or User ID, and the profile is **always** protected by the 5-letter key (cannot be turned off)
- never shown in Explore or friend suggestions
- no daily "chat" task

The limits lift automatically on the 18th birthday. Date of birth, username, gender and country cannot be changed after sign-up.

---

## Tech stack

| Area | Choice |
|---|---|
| Framework | Flutter (Dart, SDK `>=3.0.0 <4.0.0`) |
| Platforms | Android (release APK) and Web (Edge/Chrome, for testing) |
| Backend | Firebase: Authentication, Cloud Firestore, Crashlytics, App Check |
| Plan | **Spark (free)**: no Cloud Functions, no Storage |
| Package id | `com.akm.wishfinder` |

Main packages (see `pubspec.yaml`): `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_crashlytics`, `firebase_app_check`, `audioplayers`, `flutter_local_notifications`, `font_awesome_flutter`, `image_picker`, `package_info_plus`, `share_plus`, `shared_preferences`, `timezone`, `url_launcher`, `qr_flutter`, `mobile_scanner`, and a local package `material_ui`.

---

## Project structure

```
wish_finder/
├─ android/                    Android project (MainActivity.kt, proguard-rules.pro, build.gradle.kts)
├─ assets/                     images, badges, music, songs
├─ firestore.rules             database security rules
├─ pubspec.yaml
└─ lib/
   ├─ main.dart                start-up, Firebase init, error screen, full-screen mode
   ├─ store.dart               app state, listeners (parts: store_account / store_social / store_rewards)
   ├─ models.dart              AppUser, wishes, gifts, countries, constants
   ├─ clock.dart               trusted in-app time (never the device clock)
   ├─ country_zones.dart       country to time zone
   ├─ features.dart            stories, games, message deletion
   ├─ mailbox_service.dart     reward letters, admin gifts
   ├─ daily_service.dart       daily tasks and the Bonus Spin
   ├─ shop_service.dart        inventory and shop items
   ├─ shop_look.dart           frames, name styles, tags
   ├─ presence_service.dart    online / offline (5-minute heartbeat)
   ├─ profile_lock.dart        profile key lock
   ├─ friendship_service.dart  friendship dates (Friendversary)
   ├─ account_status.dart      suspend / disable / appeals
   ├─ word_filter.dart         bad-word filter
   ├─ world_events.dart        fixed-date world celebrations
   ├─ premium_fx.dart          shining top-5 career effects
   ├─ widgets.dart             shared widgets, alerts (OK boxes)
   └─ screens/                 all screens (home, profile, chat, search, shop, settings, admin ...)
```

Large screens are split into several files on purpose, so each file stays small and easy to review.

---

## Getting started

### Requirements
- Flutter SDK (stable) and Dart `>=3.0.0 <4.0.0`
- Android Studio or the Android SDK command-line tools, a JDK
- VS Code (optional) with the Flutter extension
- A Firebase project (see below)
- **Windows:** turn on **Developer Mode** (`start ms-settings:developers`) so plugins can install.

### Install and run
```bash
git clone <your-repository-url>
cd wish_finder
flutter pub get
flutter analyze
flutter run                 # a connected phone or an emulator
flutter run -d edge         # web, for quick testing
```

The `material_ui` package is a local dependency (`material_ui: any` in `pubspec.yaml`). Make sure it is available to your project before running `flutter pub get`.

---

## Firebase setup

1. Create a Firebase project (the app uses the project id `wish-finder`).
2. **Add an Android app** with the package id `com.akm.wishfinder` and place `google-services.json` in `android/app/`.
3. For web, register a web app and generate the options with `flutterfire configure` (creates `lib/firebase_options.dart`).
4. **Authentication:** enable *Email/Password*. The app asks users to confirm their email.
5. **Firestore:** create the database in production mode, then publish `firestore.rules` (Firestore → Rules → paste → Publish).
6. **Admin accounts:** the main admin is the account with the username `wishfinder`; its account id is set in `mailbox_service.dart` (`kAdminUid`). Extra support admins are listed in the document `meta/admins` (field `uids`) and can only be edited from the Firebase console.
7. **Indexes:** if the app logs a "query requires an index" error, open the link in the error and create the index.
8. **Crashlytics:** enabled in the console; release builds need the keep rules in `android/app/proguard-rules.pro`.
9. **App Check:** the app registers Play Integrity for release builds. **Do not enforce it until the app is installed from Google Play**, otherwise sideloaded builds are refused.

---

## Firestore data model

| Collection | Purpose | Who can read |
|---|---|---|
| `users/{username}` | public profile, Coins, counters, lock switches, shop looks | any signed-in account |
| `uids/{authUid}` | links an account id to its username | the owner |
| `messages` | chat messages (`participantUids`) | the two friends |
| `stories` | stories (`viewerUids`) | author and friends |
| `games`, `gameRewards` | game state and one-time win markers | the two players |
| `wishes`, `gifts` | wish and gift cards | any signed-in account (planned: only the two people) |
| `notifications`, `activity` | notifications and history | any signed-in account (planned: owner only) |
| `mailbox` | reward letters with fixed ids | the owner |
| `requests` | friend requests (`from__to`) | the two people |
| `friendships` | when two people became friends | the two people |
| `rooms`, `roomMessages` | Wish Rooms | any signed-in account (planned: members only) |
| `wishlists`, `wishclaims` | wishlist and "I'll get this" marks | friends |
| `events` | personal calendar events | the owner |
| `presence` | online state | any signed-in account |
| `inventory/{username}` | shop items and chosen looks | the owner |
| `profileKeys`, `keyIndex`, `keyCheck` | profile key lock | owner / nobody / exact-id lookup |
| `accountStatus`, `hiddenAccounts`, `appeals` | suspend, disable and appeals | owner and admin |
| `reports`, `contentReports`, `problemReports` | user, content and support reports | reporter and admins |
| `referrals`, `referralCodes` | invite codes | signed-in accounts |
| `seasonScores`, `seasonRewards`, `meta/*` | season, counters, admin list | various |
| `devices`, `dailyTasks`, `autoWishes`, `banners`, `thanks` | per-user helpers | the owner |

---

## Security rules

`firestore.rules` is the main protection of the data. Highlights:
- **Strict coins is ON** (`strictCoins()` returns `true`): Coins may only grow through a verified Mailbox claim or a milestone claim. Spending (gifts, shop) always works.
- `strictSender()` is OFF; turn it on after testing every notification and activity flow.
- Age rules are checked against the server clock (exact to the day, in the person's time zone).
- Suspended and disabled accounts cannot create messages, wishes, gifts, stories, room messages, friend requests or games.
- The worst words are rejected for chat, room messages, wishes and stories (whole words only).
- Shop looks seen by others can only be switched on when the player owns them.
- The profile key can only be asked about one exact "username_KEY" at a time; listing is impossible.

**To switch a rule flag:** open Firestore → Rules, change `return false;` / `return true;`, press **Publish**. It takes effect within about a minute and needs no app update. To undo, change it back.

**After every rules change**, test in the Rules simulator (for example: a minor setting `lockName` to false must be denied; a chat message with a banned word must be denied).

---

## Building and releasing

### Debug
```bash
flutter run
```

### Release APK
```bash
flutter clean
flutter pub get
flutter build apk --release
```
The file is created at `build/app/outputs/flutter-apk/app-release.apk`.

### Release signing
1. Create a keystore (keep it and its passwords safe and **never commit them**):
   ```bash
   keytool -genkey -v -keystore wishfinder-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias wishfinder
   ```
2. Create `android/key.properties` (listed in `.gitignore`) with `storePassword`, `keyPassword`, `keyAlias`, `storeFile`.
3. Reference it in `android/app/build.gradle.kts` for the `release` build type.
4. Add the SHA-1 and SHA-256 of the **release** key to the Firebase Android app settings.
5. Shrinking is enabled for release builds (`isMinifyEnabled` and `isShrinkResources`). Keep `proguard-rules.pro`, otherwise the release app shows "FirebaseCrashlytics component is not present".

### Play Store
- Build an app bundle: `flutter build appbundle --release`.
- Prepare a real privacy policy and terms (the links in `about.dart` are placeholders), the Play **Data safety** form, and the teen / children audience declarations (the app accepts 15 to 17 year olds).
- Only after the app is installed from Google Play, consider enforcing App Check.

---

## Admin guide

- **Suspend / Disable account:** Settings → *Suspend / Disable Accounts (Admin)* → search a user → choose a reason. Disabled accounts are hidden from everyone. For serious cases also disable the user in Firebase console → Authentication → Users.
- **Reports:** Settings → *Reports (Admin)* has two tabs: user reports, and reported stories and messages (profile, reply, suspend, dismiss).
- **Gifts and messages:** Settings → *Send Coins Gift / Message (Admin)*: to one user, several users or everyone, with a message up to 1000 characters.
- **Season rewards** are paid only when the **main admin's phone** opens the app after a season ends.
- **Support inbox:** answers to problem reports (support admins).
- Admins open every profile without the profile key.

---

## Testing checklist

Test with **two phones** (or a phone and Edge) and at least one **under-18** test account.

- [ ] Sign up (adult and under-18), log in, log out, password reset
- [ ] Add friend (search, Explore, QR), accept, remove, block
- [ ] Birthday Wish, Custom Wish (1000 characters), gift, automated wish
- [ ] Chat (adult to adult), delete for me and for everyone, report a message
- [ ] Stories: post, view, react, report, expire
- [ ] Games: invite, play to the end, win Coins
- [ ] Every Coin source: daily task, Bonus Spin, game, milestone, invite code, birthday gift, admin gift; check Coins after each claim
- [ ] Shop: buy, use, Streak Freeze after a missed day, Task Pass, Story Boost, frame, name style, tag
- [ ] Profile key: key created, view key, lock username / ID, wrong key five times, friend and admin bypass
- [ ] Under-18 limits (no chat, no rooms, no QR, key locked)
- [ ] Suspend and disable an account; appeal
- [ ] Rules simulator tests (see above)
- [ ] Release APK on a real phone: full-screen mode, notifications, no black screen at start

---

## Troubleshooting

| Problem | What to do |
|---|---|
| Release app shows a black screen or "FirebaseCrashlytics component is not present" | Keep the rules in `android/app/proguard-rules.pro` and the release block in `build.gradle.kts`. |
| `flutter pub get` says "Please enable Developer Mode" | Run `start ms-settings:developers` and switch Developer Mode on. |
| Release build fails with "An Application Control policy has blocked this file" (`gen_snapshot.exe`, `font-subset.exe`) | Windows **Smart App Control** (or a company policy) blocks Flutter's tools. Turn Smart App Control off (it has no per-folder exclusion), or build in WSL2 or a cloud service such as GitHub Actions or Codemagic. `flutter run` (debug) still works. |
| "permission denied" after turning strict coins on | Some code adds Coins directly. Turn `strictCoins()` back to `false`, publish, and find the source. Update every old app build first. |
| A query needs an index | Open the link in the error message and create the index. |
| Gradle, AGP or Kotlin version warnings | Only warnings today. Upgrade the Gradle wrapper, Android Gradle Plugin and Kotlin versions later. |
| Web screens shake while loading | Known issue, seen only in the browser (not on phones). |
| Online dots are slow to update | By design: a 5-minute heartbeat and a 7-minute online window protect the free quota. |

---

## Known limitations

- **Free plan quota:** the Spark plan allows about 20,000 writes and 50,000 reads a day. Many active users can exhaust it. Real growth needs the Blaze plan with a budget alert.
- **Privacy gaps:** any signed-in account can read the `users` collection (including dates of birth), and wishes, gifts, notifications, activity and rooms. Planned fix: add owner / participant ids and a private document for the date of birth.
- **No server logic:** without Cloud Functions, Coins, wishes, ranking and the spin result cannot be made fully tamper-proof. A modified app can still try to cheat within the limits the rules allow.
- **The profile key** is a strong deterrent against casual stalking, not a vault (5 letters can be guessed by a script).
- **Moderation** is partly in the app: the full word filter (spellings), search hiding and list hiding of disabled accounts can be skipped by a modified app.
- **Photos** are stored as text inside the database (slow and costly). Proper fix: Firebase Storage (Blaze plan).
- **No push notifications** while the app is fully closed (needs Cloud Functions).
- **Season rewards** depend on the admin's phone.
- **Real-money purchases** are not available (they need Google Play Billing and a published app).
- Friendversary cards exist only for friendships made after the feature was added.
- Old accounts with the country "United Kingdom" keep it.

---

## Pre-launch checklist

- [ ] Clear every `flutter analyze` item and test on real devices
- [ ] Release signing key created and its SHA fingerprints added to Firebase
- [ ] Real Terms, Privacy and Copyright links (replace the placeholders)
- [ ] Privacy fix for readable collections and dates of birth
- [ ] Presence and read/write usage checked against the free quota (or move to Blaze with a budget alert)
- [ ] `strictCoins()` ON and tested; consider `strictSender()` ON
- [ ] App Check enforced only after Play distribution
- [ ] Play Data safety and teen audience forms completed
- [ ] Backup plan for the admin account and the keystore

---

## Roadmap

Ideas, cheapest first: home-screen widget, time-capsule wishes, Hindi and other languages, weekly summary, Surprise Planner, group gifts, birthday wall, friendversary sharing, push notifications and voice wishes (Blaze plan), real-money Coin packs (Play Billing).

---

## Contributing

1. Create a branch for your change.
2. Keep files small and readable; follow the existing style (`flutter analyze` must be clean).
3. Never commit `google-services.json` for another project, keystores, `key.properties`, passwords or API keys.
4. Describe what you changed and how you tested it in the pull request.

---

## License and contact

- **License:** all rights reserved by the owner (add your chosen license here, for example MIT, if you want to open the code).
- **Support email:** shown in the app under Settings → Contact Support.
- **Copyright page:** set the real address in `lib/extra_links.dart` (`kUrlCopyright`).

© WISH FINDER. All rights reserved.

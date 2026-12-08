# Laqait – KFUPM Campus Lost & Found

SWE 463 · Term 261 · Group 05 · Phase 4 (final app)

Laqait helps KFUPM students get lost things back. Anyone who finds an item
posts it with a photo and the building where it was found; anyone who lost
something posts what they lost. Students browse and search the reports, see
them on a real map of the campus, chat with the finder or owner inside the
app, and get a notification when a found item looks like something they
lost. When the item is back with its owner, the report is marked as
recovered. Only `@kfupm.edu.sa` accounts can sign up.

| Member | ID |
|---|---|
| Naif Alenizi | 202154090 |
| Rayan Alsaedi | 202169810 |
| Faisal Alsulami | 202175830 |
| Turki Alslamah | 202172030 |

## Features

| # | Feature | Status |
|---|---|---|
| F1 | **Post a found report with a photo**: photo (required for found items), title, description, category, building and date/time. The photo goes to Supabase Storage. | Implemented |
| F2 | **Post a lost report**: same form, photo optional. | Implemented |
| F3 | **Browse and search**: Home shows the latest reports; Search filters by text, Lost/Found, category, building and date. | Implemented |
| F4 | **Real-time chat**: "Message owner / Message finder" on a report opens one chat per report and person. New messages arrive live (Supabase Realtime) with unread counts on the Chats tab. | Implemented |
| F5 | **Mark as recovered**: the owner of a report marks it as recovered; it changes on every phone at once. | Implemented |
| F6 | **Smart-match notifications**: when a report is posted, a database trigger pairs active lost and found reports from different people with the same category, dates at most 14 days apart, and the same building or a shared word in the title. The owner of the lost report is notified. Alerts arrive live; "It's mine" opens a chat with the finder. | Implemented |
| F7 | **Real campus map**: KFUPM drawn from OpenStreetMap data (sharp when zoomed, light and dark). Full map with a pin per building that has open reports, a map picker for the report building, and the pin on each report. | Implemented |
| F8 | **Saved reports**: bookmark any report; the list is kept on the phone. Clear failure states: offline copy with its time and Retry, full error with Try again, "no longer available" rows, and Undo after removing. | Implemented |

**8 of 8 features implemented.** The app also has a splash screen,
onboarding, light and dark mode and an offline mode (see below).

## Run the app

Requirements: Flutter 3.47 (Dart 3.4 or newer) and an Android phone or
emulator.

```bash
git clone https://github.com/TurkiAlslamah/swe463.git
cd swe463
flutter pub get
```

Create `env.json` in the project folder. It holds the Supabase keys, is
git-ignored and must **never be committed**. `env.example.json` shows the
format; the values are in Supabase under **Project Settings → API Keys**.

```json
{
  "SUPABASE_URL": "https://YOUR-PROJECT-ID.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "YOUR-PUBLISHABLE-KEY"
}
```

```bash
flutter run --dart-define-from-file=env.json
```

Build the release APK (output: `build/app/outputs/flutter-apk/app-release.apk`):

```bash
flutter build apk --release --dart-define-from-file=env.json
```

A build without `env.json` starts, but every screen that needs the server
shows "This build has no server keys".

## Supabase setup (once)

1. Create a project at https://supabase.com.
2. **SQL Editor** → run `supabase/schema.sql`: profiles, reports, chat,
   notifications with the smart-match trigger, row-level security, the
   `report-photos` bucket, the KFUPM-email check and Realtime. It is safe
   to run again.
3. **Authentication → Sign In / Providers → Email** → turn **off**
   "Confirm email", so new accounts can sign in at once.
4. Sign up the two demo accounts in the app: `demo@kfupm.edu.sa` (owns the
   sample reports) and `test@kfupm.edu.sa` (the account to test with). Their
   passwords are given privately in the report, not here.
5. **SQL Editor** → run `supabase/seed.sql` for the sample reports, one
   chat and one match alert.

## Offline behaviour

- After every successful load the report list is saved on the phone
  (`ReportCache`, shared_preferences).
- If the server cannot be reached, every screen keeps working with that
  copy (read only). Search and Saved Reports say it is an offline copy,
  show the time it was saved and offer Retry. Search filters work on it
  too.
- If there is no copy yet, the screens show an error with Retry instead
  of an empty list.
- Saved report IDs are always on the phone, so the saved list is never lost.
- Posting, chat and notifications need a connection and show an error
  message when it fails. The app reloads everything when it comes back to
  the foreground.

## Project structure

```
lib/
├── main.dart          app start, providers, reload on sign-in and on resume
├── app_router.dart    go_router routes, sign-in redirect, bottom navigation
├── models/            Report, Building, AppUser, Conversation, Message, MatchNotification
├── providers/         AuthProvider, ReportsProvider, SavedProvider, ChatProvider, NotificationsProvider
├── services/          Supabase, auth, reports, report cache, chat, notifications, buildings
├── screens/           one file per screen
├── widgets/           ReportCard, CampusMap, ReportPhoto, StatusChip, EmptyState, ...
├── theme/             AppColors (light/dark) and AppTheme
└── utils/             form validators
assets/                campus_map.json, buildings.json, fonts
supabase/              schema.sql, seed.sql
test/                  unit and widget tests (fakes.dart = in-memory services)
```

- **State management: Provider.** Screens only talk to providers; providers
  only talk to services. A change made on one screen (or arriving live
  from another phone) shows on every screen at once.
- **Routes (go_router):** `/splash`, `/onboarding`, `/sign-in`, `/sign-up`;
  tabs `/home`, `/search`, `/report`, `/chats`, `/account`; pages
  `/notifications`, `/map?building=ID`, `/map-picker`, `/reports/:id`,
  `/saved`, `/chats/:id`. Signed-out users are sent to Sign In.
- **Services:** `SupabaseService` (start-up and keys), `AuthService`,
  `ReportService` (reports table, photo bucket, Realtime), `ReportCache`
  (offline copy), `ChatService`, `NotificationService`, `BuildingService`
  (`assets/buildings.json`).

## Testing

```bash
flutter analyze   # must print "No issues found!"
flutter test      # must print "All tests passed!"
```

The tests use in-memory fakes of the Supabase services (`test/fakes.dart`),
so they run without a network.

| File | What it covers |
|---|---|
| `widget_test.dart` | App start, first-launch onboarding, Sign In validation, sign in opens Home |
| `validators_test.dart` | KFUPM email, password and name rules |
| `sign_up_test.dart` | Sign Up errors, password mismatch, successful sign up, server error |
| `new_report_test.dart` | New Report: required fields, photo rule for found items, camera/gallery sheet, blocked camera message |
| `home_test.dart` | Home headline and the busiest building on the map preview |
| `report_card_test.dart` | Report card text, Lost/Found tag, tap, date labels |
| `report_service_test.dart` | Report ↔ database mapping, offline cache, offline load, live updates, posting |
| `reports_provider_test.dart` | Search filters alone and combined, no match, mark recovered, offline refresh as the screens see it |
| `saved_provider_test.dart` | SavedProvider storage and failures; Saved Reports screen: list, Undo, missing report, offline banner, full error, empty state |
| `chat_provider_test.dart` | Starting chats, sending, live messages, unread counts, errors |
| `notifications_provider_test.dart` | Match alerts, unread count, mark read, live arrival |
| `building_service_test.dart`, `campus_map_test.dart` | Building list and the OpenStreetMap campus map |

### Manual tests (Android emulator, release APK)

Run on 8 December 2026 on the Android emulator (Pixel profile, Android 16)
with the release APK of commit `6fd4020`, connected to the live Supabase
project. Phone A was the emulator; phone B was the web build in Chrome,
signed in as a second account.

| ID | Feature | Steps | Expected result | Result |
|---|---|---|---|---|
| M1 | Sign up / in | Sign up with a Gmail address, then with an `@kfupm.edu.sa` address | Gmail is refused with a message; the KFUPM account opens Home | Pass. Gmail refused with "Use your @kfupm.edu.sa email"; the new KFUPM account opened Home |
| M2 | F1 | Report tab → "I found something" → try to post without a photo, then take a photo with the camera and fill the form → Post report | Without a photo: error. With it: "Report posted"; the report with its photo is on Home, Search and My Account | Pass. Error without a photo; with a camera photo "Report posted", and the report was on Home, Search and My reports |
| M3 | F2 | Report tab → "I lost something" → fill the form without a photo → Post report | Report posted; it shows under Lost reports | Pass. "Black notebook" (Building 9) posted and listed under Lost |
| M4 | F3 | Search: type "keys", then add a category, building and date chip; tap Clear all | Only matching reports, with the result count; Clear all shows every report again | Pass. Text + Keys + Building 22 + date gave "1 result" (House keys); Clear all showed every report. Minor: the keyboard opens again after each filter sheet closes |
| M5 | F7 | Open the full campus map; tap a building with a pin. New report → choose the building on the map | The reports of that building are listed; the chosen building is filled in the form | Pass. Building 6 listed its reports; the picker filled "Building 9" in the form |
| M6 | F4 | Phone A opens a report of account B → Message owner → send a message | Phone B gets the message live and an unread badge on Chats | Pass. Phone B's Chats badge showed 1 and the message was listed with an unread count, without refreshing |
| M7 | F5 | Owner opens their report → Mark as recovered → confirm | Status becomes Recovered on both phones without refreshing | Pass. Phone B showed Recovered without refreshing. Minor: phone B still offered "Message owner" on the recovered report |
| M8 | F6 | Account A posts a lost "Casio calculator" (Electronics, Building 6); account B posts a found one in the same building | A gets a match alert live; "It's mine" opens a chat with B | Pass. A's bell count went up live and the match card showed both reports (Electronics, Same building, Same day); "It's mine" opened a chat with B |
| M9 | F8 | Open a report → bookmark it → Account → Saved reports → remove it → Undo | The report is listed; it disappears and comes back with Undo | Pass. The "Saved · Undo" bar closed by itself; the report was listed, removed and brought back with Undo |
| M10 | F8 failure | Open Saved reports, turn on airplane mode, pull down | Banner "Couldn't refresh your saved reports" with the time of the saved copy; the list stays | Pass. Banner with "Showing the copy saved on this phone at 8:20 PM" and Retry; the list stayed |
| M11 | Offline | Airplane mode → close and reopen the app → Home and Search → try to post a report | The saved copy is shown with an offline note; posting shows an error, nothing crashes | Pass. Home and Search showed the saved copy with an offline note; posting showed "No connection. Check your internet and try again." and nothing was posted |
| M12 | Dark mode | Switch the phone to dark mode; open Home, Search, map, a report, Chats, Saved | Every screen is readable; the map follows the dark theme | Pass. Every screen was readable and the map used its dark style |
| M13 | Sign out | Account → Sign out → confirm | Back on Sign In; signing in as another user shows only their data | Partial. Back on Sign In, and the second user saw only their own reports, chats and alerts, but the first user's saved reports were still listed (see Known limitations) |

## Screenshots

Taken on the Android emulator (Pixel profile, Android 16) running the
release APK, connected to the live Supabase project (light mode). More
screens, including the error and offline states, are in `docs/screenshots`.

| Home | New report | Campus map |
|---|---|---|
| ![Home](docs/screenshots/home.png) | ![New report](docs/screenshots/new_report.png) | ![Campus map](docs/screenshots/map.png) |

| Report details | Chat | Match alerts |
|---|---|---|
| ![Report details](docs/screenshots/report_details.png) | ![Chat](docs/screenshots/chat.png) | ![Match alerts](docs/screenshots/notifications.png) |

| Search | Saved reports | Account |
|---|---|---|
| ![Search](docs/screenshots/search.png) | ![Saved reports](docs/screenshots/saved.png) | ![Account](docs/screenshots/account.png) |

## Known limitations

- Match alerts and new chat messages arrive while the app is open (Supabase
  Realtime). There are no push notifications when the app is closed; the
  alerts are waiting in the Notifications tab the next time it opens.
- Matching is rule-based (same category, at most 14 days apart, same
  building or a shared word in the title). It does not compare photos.
- One photo per report. A report's text cannot be edited after posting.
- There is no "forgot password" flow; Supabase Auth supports it, but the
  app has no screen for it yet.
- Offline mode is read-only: posting, chat and match alerts need a
  connection. When the connection comes back, Home and Search refresh with
  pull to refresh, but the Chats list needs its Retry button.
- Saved reports are stored on the phone, not in the account. They are not
  shared between two phones of the same user, and if a second user signs
  in on the same phone they see the first user's saved list (test M13).
- The interface is in English (Arabic titles and search words work).
- Tested on Android. The iOS project is configured (camera and photo
  permissions) but was not run on an iPhone.

## Team contributions

Every member committed their own work to `main`. Run
`git log --author="NAME" --stat` to see each member's commits and files.

| Member | Main work | Evidence |
|---|---|---|
| Turki Alslamah | Supabase database (schema, row-level security, chat, smart-match trigger, Realtime), report data layer and offline cache, chat and notifications, campus map, theme, Home, New Report, release build fixes, manual tests and screenshots | `git log --author="TurkiAlslamah"` |
| Naif Alenizi | Sign in and sign up (Supabase Auth), form validation, splash and onboarding, Account screen, widget and validator tests, final report | `git log --author="Naif Alenizi"` |
| Faisal Alsulami | Report details, report cards and status chips, map picker on the campus map, building data, building and card tests | `git log --author="FaisalBB33"` |
| Rayan Alsaedi | Search with filters, Saved Reports and its failure states, skeleton loading, provider tests, README | `git log --author="Rayan Alsaedi"` |

## Design

- Phase 2 Figma file: https://www.figma.com/design/0XBLZVZvW2cGIPAJPEDb13
- Final V2 Figma file: https://www.figma.com/design/fiqBjMxsiE22kCqb7tHiqW

Main differences between the Phase 2 design and the final app:

- New visual identity "Sand & clay": terracotta for actions, olive for
  found, blue for lost, Alexandria and Readex Pro fonts, and a dark mode.
- The placeholder map image became the real KFUPM campus from
  OpenStreetMap, with a full map screen and pins on real buildings.
- Splash and onboarding screens were added before Sign In.
- Chat and notifications work for real (Supabase Realtime and a matching
  trigger) instead of sample screens.
- Saved Reports got clear failure states (offline copy banner, full error,
  "no longer available" rows), following the Phase 3 feedback.
- Search uses horizontal filter chips with a Lost/Found choice.

## Sources and licences

- **Campus map and building positions:** © OpenStreetMap contributors,
  licensed under the Open Database License (ODbL) 1.0,
  https://www.openstreetmap.org/copyright. Converted into
  `assets/campus_map.json` and `assets/buildings.json`; the map shows the
  credit "© OpenStreetMap".
- **Fonts:** Alexandria and Readex Pro, SIL Open Font License 1.1
  (`assets/fonts/OFL.txt`).
- **Icons:** Material Icons by Google, bundled with Flutter. The copy in the
  Flutter SDK comes with a Creative Commons Attribution 4.0 licence
  (`materialicons_license.txt`); Google also publishes the icons under
  Apache 2.0.
- **Flutter SDK:** BSD-3-Clause.
- **Packages** (licence read from each package's LICENSE file):

| Package | Used for | Licence |
|---|---|---|
| `supabase_flutter` | Auth, database, photo storage, Realtime | MIT |
| `provider` | Shared state | MIT |
| `go_router` | Routes and redirects | BSD-3-Clause |
| `image_picker` | Choosing the item photo | BSD-3-Clause (its LICENSE also includes aFileChooser code under Apache 2.0) |
| `shared_preferences` | Saved report IDs and the offline copy | BSD-3-Clause |
| `intl` | Date and time formatting | BSD-3-Clause |
| `flutter_lints` (dev) | Lint rules for `flutter analyze` | BSD-3-Clause |

- **Photos:** the app ships no photos; item photos are uploaded by its
  users to Supabase Storage. The sample photos on the demo account's
  reports and the item photos in the Figma mock-ups were generated with
  Figma's AI image tool.

## AI use disclosure

The team used Claude (Anthropic) through Claude Code during this project.
It helped us to:

- design the V2 screens in Figma and generate the sample item photos,
- convert the OpenStreetMap data into the app's map files,
- draft and review code: the Supabase schema and its tests, the theme,
  the campus map widget, chat, notifications, the offline cache, the V2
  restyle of the screens, and many of the tests,
- run the manual tests and take the screenshots: it drove the Android
  emulator and the second account in Chrome; each result in the table is
  what the app showed in that run,
- draft plans and documentation, including this README.

Each member read, ran and tested the code they committed, changed it
where needed, and can explain it.

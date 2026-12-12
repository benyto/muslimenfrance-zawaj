# Rencontre mobile

Native Flutter application for Android and iOS, sharing the web application's
Supabase accounts/database and Fastify API.

## Implemented features

- Email OTP request, verification, resend cooldown, expiry/error states and logout.
- Session persistence in OS secure storage; automatic token refresh through Supabase.
- French, English and Arabic interfaces, RTL, localized catalogs and system locale fallback.
- Shared brand themes with Light, Dark and System modes; preferences persist locally.
- Profile creation/editing: identity, birthdate, biography, relationship text, multiple
  origins, catalog languages and versioned sensitive-data consent.
- Complete optional profile fields: physical details, education/work, culture/faith,
  family/lifestyle and up to 20 interests. Shared option codes have French, English
  and Arabic labels; existing unknown values are preserved on unrelated edits.
- City selection through debounced, accent-normalized commune search (20 results
  per query), with stale-response protection and clearing an existing selection.
- Member detail uses a photo-led header, readable section cards and responsive
  fact grids for biography, family, culture, appearance and work. Empty fields and
  sections are hidden. Photos open a full-screen gallery at the tapped index, with
  swipe/arrow paging, a photo counter, pinch/double-tap zoom and reset/close controls.
  The viewer reuses authorized RPC photos and signed-URL refresh, stays behind the
  login/approval guards, and hides member navigation while open.
- Member detail displays authorized profile attributes from the existing RPC. Optional values stay nullable, including the distinction between no children
  and an unspecified answer. Invalid fields scroll into view when saving.
- Approval-aware navigation, moderation states and unsaved-edit protection.
- My profile opens the saved owner view; Edit opens a separate form with unsaved
  edit protection. A fixed completion panel is shown below 90%; Edit remains
  available at every completion level. The score uses optional fields, saved text
  (including pending edits) and owner photos, matching the web's criteria.
- Owners can view their saved attributes, pending text and uploaded photos before
  approval; moderation status remains visible and discovery access stays guarded.
- Edit profile has a fixed Save bar and hides the member bottom navigation.
- My profile offers separate Edit profile and Edit photos buttons. The profile
  form contains no photos; the dedicated photo screen handles uploads, visibility
  and deletion.
- Photo editing supports camera/library selection, upload (10 photos, 12 MiB each),
  confirmed removal and public/private visibility with moderation labels. Changes
  save immediately through the existing API; uploads start private/pending. The
  bounded native picker downsizes selections before upload; final processing and
  metadata removal stay on the server. No upload is automatically retried.
- Native image selection uses pinned `image_picker` 1.2.2. iOS photo/camera usage
  descriptions ship in French, English and Arabic. Android interrupted selections
  are recovered at startup, bound to the initiating profile and require confirmation.
- Origin-country flags beside aliases on discovery cards/rows, Favorites and
  profile details. All selected countries are shown, wrapping when needed; accessible labels
  name all countries. Flags remain visible without photos and are no longer
  overlaid on gallery images. The owner view uses saved origins. Legacy single-country responses are supported.
  Apply `supabase/migrations/20261206010000_discovery_origin_flags.sql` to the
  shared database to include origins in discovery results. Existing servers still
  load normally before migration, with flags omitted from discovery.
- Discovery Cards/List switch with a persisted device preference. Rows show a
  thumbnail, nickname, age and city; switching preserves loaded results and filters.
- Paginated discovery with gender, age, origin and language filters; authorized member
  detail and batched private Storage signed URLs (10-minute expiry, refresh at 8 minutes).
- Messaging tab with conversation previews and unread badges, plus Send a message
  from member details. Chat supports 30-message pages, stable timestamp/ID cursors,
  realtime inserts and read receipts, and direct API sending with server approval
  and subscription checks. API/realtime rows are deduplicated; failed sends keep
  the draft and are never retried automatically. Only visible received messages
  in the foreground chat are marked read. Reconnect reloads the newest page;
  previous history can be loaded again. Inbox/chat refresh on resume and offer
  manual refresh. Account changes clear drafts and dispose subscriptions.
- Discovery cards/rows show a chat icon only for an existing discussion, with a
  badge for positive incoming unread counts. Totals and zero counters are omitted
  from lists. Member details retain start/resume actions and conversation totals.
  Apply `supabase/migrations/20261206020000_conversation_message_counts.sql`
  to enable totals on the shared web/mobile RPC. Older servers still support
  unread counts and resuming, with unknown totals omitted.
- Foreground message banners show the sender and a short preview, open the chat
  on tap, and dismiss automatically or with Close. They stay silent for read
  updates, duplicate deliveries, ignored senders, background delivery and a chat
  already visible at its latest messages. Banners clear on background/logout.
- Locked placeholders appear for hidden private photos in the profile carousel
  and fullscreen gallery, including private-only profiles. Each slot offers the
  access-request action or shows Request sent, without fetching a private URL.
- Private-photo access requests on member details, pending/granted management
  from My profile and Settings, and confirmed sharing/revocation from chat.
  Owners can approve/decline and revoke grants even while their profile is pending.
  Requesters see declined/revoked requests as pending, matching backend privacy
  rules. Refresh/resume reloads authorized photo keys and signed URLs; clients
  never infer private paths or write access rows directly. No new migration is needed.
- Favorites reuse discovery photo cards/compact rows, authorized thumbnails,
  age/city/origin details and chat indicators, sharing the saved layout preference.
- Profile favorite toggle, saved profiles and ignored profiles in Settings, and
  confirmed ignore/undo actions on member details and chat. Ignore preserves the
  web's directional behavior: it hides discovery/inbox entries without preventing
  the other member from viewing the profile or sending messages.
- Profile reporting from the overflow menu and received-message reporting by long
  press. Localized reason selection and optional details use the existing report
  API, with duplicate/rate-limit handling and no automatic submission retries.
- Account privacy/email settings save independently of the profile form: online
  visibility, new-message email opt-in and per-conversation cooldown (including
  existing custom values). Failed writes reload server state without automatic retries.
- Account data export uses the authenticated GDPR API and the native share sheet
  to save/share JSON. Temporary export files are removed after sharing; export
  caches are cleared at startup and account changes. A late export is discarded
  after logout or an identity change.
- Account deletion requires explicit confirmation, validates the API success
  response and clears export caches, local auth and account image/provider caches.
  A failed or uncertain API result keeps the member signed in; there is no
  automatic deletion retry. Subscription cancellation remains server-owned.
- Authenticated API verification via `/health/me`, account cache cleanup and foreground refresh.

Subscription billing and push notifications are still on the roadmap. Administration stays on the web. This is an internal
foundation build, not a feature-complete store release.

## Requirements

- Flutter **3.38.6**, Dart **3.10.7** (`.fvmrc` records the SDK version).
- Node **24.19.0** for reproducible reference-catalog generation/checks.
- Android SDK/Java 17 (Android minimum API 24 / Android 7).
- macOS, Xcode and CocoaPods for iOS (minimum iOS 15).

Dependencies are resolved in `pubspec.lock`. Do not upgrade the Flutter SDK or
package set as a side effect of ordinary feature work.

## Run

From `mobile/`:

```sh
flutter pub get --enforce-lockfile
cp config/development.example.json config/development.json
# Fill in the client configuration, then:
flutter run --dart-define-from-file=config/development.json
```

Configuration files in `config/` are ignored, except the example. Values supplied
with Dart defines are compiled into the app. Use only a Supabase publishable key
(or legacy anon key), never service-role/secret credentials. The app rejects
recognized server keys. With missing configuration, language/appearance controls
remain usable and sign-in is unavailable; no fabricated member data is shown.

`API_URL` and `SITE_URL` are the existing API/web origins. On the Android emulator,
use `http://10.0.2.2:8787` to reach a locally running API. On the iOS simulator,
`http://localhost:8787` reaches the Mac. Physical devices need a reachable LAN or
HTTPS endpoint. Android cleartext access is enabled only in debug builds; release
configuration requires HTTPS. For iOS development, prefer HTTPS (no blanket ATS
exception is installed).

Both clients accept 6–10 digit codes; Supabase validates the exact code. No client
OTP length setting is needed. Set `OTP_RESEND_SECONDS` to the server cooldown
(default: 60 seconds). The UI cooldown supplements server rate limits.

## Enable emailed codes

Web and mobile both use emailed OTP codes. The shared template at
`../supabase/templates/magic_link.html` contains `{{ .Token }}` only, with no
login URL. Supabase still calls the passwordless template **Magic Link** in its
dashboard and configuration; this name does not require link-based login.

For the hosted project, paste that template into **Magic Link** and **Confirm
Signup** under Auth email templates, and use the subject “Votre code de connexion
Rencontre”. Deploy the OTP-capable web build as part of the same rollout. The
local Supabase config already points both templates to this file. Existing
sessions remain valid; both clients verify codes with type `email`.

SQL migrations do not update hosted email templates. No hosted Auth settings or
real member accounts were modified while creating this app. Test login/signup
with dedicated staging accounts. OTP login needs no auth deep-link registration.
The web's old `/auth/verify` URL sends visitors to code login and does not redeem
URL tokens. Set web `VITE_AUTH_OTP_RESEND_SECONDS` and mobile `OTP_RESEND_SECONDS` to
match the server cooldown.
The email template currently uses French; locale-specific transactional email is
separate server work. The original French consent text is displayed verbatim
until reviewed translations are supplied; UI translations do not change the
recorded consent version.

## Development and checks

```sh
# From repository root, after changing shared countries/languages/profile options/consent:
node mobile/tool/sync_catalogs.mjs

# From mobile:
node tool/sync_catalogs.mjs --check
node tool/check_l10n.mjs
flutter gen-l10n
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
flutter build ios --simulator --debug
```

Generated localization sources are ignored and rebuilt by Flutter. Add UI copy to
all three ARB files using placeholders/plural rules, not string concatenation.
The catalog generator copies stored codes and consent verbatim and derives
English/Arabic country/language labels with Node's CLDR data. Profile-option
translations live in `tool/profile_option_translations.json`, keyed by the shared
codes; generation fails when that vocabulary changes without matching translations. Changing interface language does not
change profile languages or filters. CI checks translation coverage, catalog
parity, formatting, analysis, tests and Android/iOS builds.

### Launch on the iOS simulator

Xcode 27 uses Device Hub instead of the standalone Simulator app.
On this Xcode installation, `flutter run` also rejects concrete simulator destinations
even though the app builds and installs correctly. Use the launcher from `mobile/`:

```sh
./tool/run_ios_simulator.sh
```

It selects a booted simulator (or an available iPhone), boots it and opens Device Hub
(Xcode 27+) or Simulator (older Xcode),
builds the app with your local configuration, installs it and launches it. It can
also find the SDK used by the existing Flutter build if `flutter` is missing from
PATH. For a fresh checkout, put Flutter on PATH or set `FLUTTER_BIN`.

```sh
./tool/run_ios_simulator.sh --device <simulator-uuid>
./tool/run_ios_simulator.sh --attach  # connect Flutter for hot reload
```

In VS Code, open **Run and Debug**, select **Rencontre — iOS Simulator**, and
press **F5**. Launch/task configurations exist both at the repository root and in
`mobile/.vscode`, so either folder can be opened as your workspace. The prelaunch
task builds/installs/opens the app, then the Dart debugger attaches for breakpoints
and hot reload. The launcher captures the Dart VM service URL in the ignored
`.dart_tool/ios-vm-service.json` file, which VS Code reads directly. This avoids
simulator discovery hanging at “Flutter: Attaching…” after the app has already
started, and avoids invoking the failing `flutter run` build path.

The simulator attach configurations and `--attach` launcher explicitly use
`--no-track-widget-creation`, matching this SDK's `flutter build ios` output.
Mixing an untracked build with the attach compiler's tracked default can make
hot reload throw constructor-mismatch errors (for example `MaterialApp.router`).
After changing these debugger options, stop the old debug session and launch
again with F5; an existing attach process keeps its original compiler options.

The checked-in configuration targets this machine's iPhone 16 Pro simulator UUID.
To use a different simulator, update `deviceId` in `launch.json` and the matching
`--device` argument in `tasks.json`. Do not add `--attach` to that task: VS Code
performs the attach after the task finishes.

Use `--config config/other.json` for another environment. Running the launcher
from another working directory also works; configuration paths are relative to
`mobile/`. It does not erase simulator data or change signing accounts. The
underlying build/install/launch flow has been verified. The user confirmed hosted
OTP login works on both mobile and web; real-device session persistence is still
a separate integration check.

Debug simulator builds target the host architecture to avoid Xcode 27's
multi-architecture `lipo` issue with this Flutter SDK. iOS signing is intentionally
not tied to a developer account; choose your team in Xcode before physical-device
installation. Android release signing is not configured for store distribution.

Local verification: analysis is clean and all 191 tests pass. Android debug APK
and iOS simulator builds succeed with the native photo picker. Tests cover OTP,
profile editing, sticky controls, photo mutations/recovery, authorized payloads,
large text and all locale/theme combinations. Native startup was visually checked
previously in English/light and Arabic/dark.

After adding a native plugin (photo picker or export sharing), stop and relaunch
with the VS Code launch task;
hot reload alone cannot register the new plugin. Real-device camera/HEIC selection
and live upload/delete/visibility still need staging device checks. The picker uses
native selection and system permissions; iOS simulator HEIC limitations are noted
in the [official plugin documentation](https://pub.dev/packages/image_picker).

Widget and repository contract tests use fake repositories/HTTP clients and make
no live backend calls. They verify
OTP flows, guarded navigation, identity cleanup, state preservation and narrow
layouts with large text in both themes and all three locales. Live email delivery,
secure-storage persistence on real devices, two-platform backend integration and
store signing remain integration/release checks. Private-photo request/grant
parity across two real accounts still needs staging verification; private photos
must be approved to appear as member-gallery placeholders. Favorites, ignore/undo
and profile/message reporting also need cross-account staging verification. Revocation
prevents newly issued signed URLs; previously issued URLs can remain usable for
up to their existing 10-minute lifetime, as on the web. Messaging still needs a staging
test with two accounts across web/mobile and physical devices, including
reconnects, read receipts and subscription denial. Typing indicators and push
notifications are deferred.

Audio/video calling is deferred until the core native implementation is complete.
The agreed first version is iOS/Android only, with both users online and both apps
open in the foreground: peer-to-peer WebRTC, Supabase signaling and Cloudflare
managed TURN as a connectivity fallback. See the
[deferred calling plan](FLUTTER_IMPLEMENTATION_PLAN.md#deferred-native-audiovideo-calls)
for scope, authorization, cost references and acceptance checks.

Export sharing uses pinned `share_plus` 13.3.1 with `path_provider`. Android's
Gradle plugin is 8.12.1 to satisfy the sharing plugin's requirements. A full rebuild
is required to register this plugin; hot reload/hot restart alone is insufficient.
Native share/save destinations and successful/failed account deletion still need
staging-device checks with disposable accounts; automated deletion tests use fakes.

See [the implementation plan](FLUTTER_IMPLEMENTATION_PLAN.md) for the full roadmap.

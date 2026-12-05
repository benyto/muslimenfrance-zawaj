# Rencontre mobile

Native Flutter application for Android and iOS, sharing the web application's
Supabase accounts/database and Fastify API.

## Available in this foundation

- Email OTP request, verification, resend cooldown, expiry/error states and logout.
- Session persistence in OS secure storage; automatic token refresh through Supabase.
- French, English and Arabic interfaces, RTL, localized catalogs and system locale fallback.
- Shared brand themes with Light, Dark and System modes; preferences persist locally.
- Profile creation/editing: identity, birthdate, biography, relationship text, multiple
  origin countries, catalog languages and versioned sensitive-data consent.
- Approval-aware navigation, moderation states and unsaved-edit protection.
- Paginated discovery with gender, age, origin and language filters; authorized member
  detail and batched private Storage signed URLs (10-minute expiry, refresh at 8 minutes).
- Authenticated API verification via `/health/me`, account cache cleanup and foreground refresh.

Messaging, photo upload/access management, the remaining detailed profile fields,
favorites/ignores/reports, subscription billing, push, data export and account deletion
are still on the roadmap. Administration stays on the web. This is an internal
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

`OTP_LENGTH` and `OTP_RESEND_SECONDS` must match the Supabase project's actual
settings (example: 8 digits and 60 seconds). The UI cooldown supplements the
server's verification and rate limits.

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
URL tokens. Set web `VITE_AUTH_OTP_LENGTH` / `VITE_AUTH_OTP_RESEND_SECONDS` and
mobile `OTP_LENGTH` / `OTP_RESEND_SECONDS` to match the actual Supabase settings.
The email template currently uses French; locale-specific transactional email is
separate server work. The original French consent text is displayed verbatim
until reviewed translations are supplied; UI translations do not change the
recorded consent version.

## Development and checks

```sh
# From repository root, after changing shared countries/languages/consent:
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
English/Arabic labels with Node's CLDR data. Changing interface language does not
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
and hot reload. This avoids invoking the failing `flutter run` build path.

The checked-in configuration targets this machine's iPhone 16 Pro simulator UUID.
To use a different simulator, update `deviceId` in `launch.json` and the matching
`--device` argument in `tasks.json`. Do not add `--attach` to that task: VS Code
performs the attach after the task finishes.

Use `--config config/other.json` for another environment. Running the launcher
from another working directory also works; configuration paths are relative to
`mobile/`. It does not erase simulator data or change signing accounts. The
underlying build/install/launch flow has been verified; real hosted OTP login
still needs a staging mailbox and the hosted email-template update.

Debug simulator builds target the host architecture to avoid Xcode 27's
multi-architecture `lipo` issue with this Flutter SDK. iOS signing is intentionally
not tied to a developer account; choose your team in Xcode before physical-device
installation. Android release signing is not configured for store distribution.

Local verification: analysis is clean, 28 tests pass, Android APK and iOS simulator builds succeed, and native startup was visually checked in English/light and Arabic/dark.

Widget tests use fake repositories and make no live backend calls. They verify
OTP flows, guarded navigation, identity cleanup, state preservation and narrow
layouts with large text in both themes and all three locales. Live email delivery,
secure-storage persistence on real devices, two-platform backend integration and
store signing remain integration/release checks.

See [the implementation plan](FLUTTER_IMPLEMENTATION_PLAN.md) for the full roadmap.

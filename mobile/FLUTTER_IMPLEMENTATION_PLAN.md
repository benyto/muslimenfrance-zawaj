# Flutter mobile implementation plan

Repository review: 5 December 2026. Updated for the multiple-origin and language-catalog changes in `20261205100000_profile_origins_and_languages.sql` (database migration applied, as reported by the user; not independently verified). Status: Flutter foundation and complete profile editing implemented in `mobile/`; the remaining sections describe the full target architecture and roadmap. See `mobile/README.md` for implemented features, commands and pending integration checks. Target: Android and iOS using the existing member accounts and backend. Required from the foundation: multiple interface languages, centralized theming, and light/dark/system appearance. French is the fallback language; the initial implementation provides French, English and Arabic.

## 1. Recommended approach

Build a Flutter client inside `mobile/`, with native screens and navigation, connected to the existing Supabase project and Fastify API. Keep the web app operational and retain the web administration interface. No separate mobile data migration or second authentication system is needed. The user reports the shared multiple-origin/language migration is applied; verify schema parity against the selected environment during integration.

Reuse the database, RLS policies, RPCs, photo processing, moderation, subscription enforcement and GDPR operations. Reimplement presentation, client state, validation and device integrations in Dart. TypeScript components and Zod schemas cannot be imported into Flutter.

The first milestone should prove email OTP login, an approved member's discovery query and an authenticated API request on physical Android and iOS devices, with localization and theme preferences already wired into the application root. This validates the most important integration assumptions before building all screens.

## 2. Existing project structure

| Location | Current responsibility | Mobile treatment |
| --- | --- | --- |
| `apps/web` | Vite, React Router SPA, Tailwind, member and admin UI | Reference for behavior, copy, visual tokens and screen coverage |
| `apps/web/app/routes.ts` | Public, authenticated, approved-member and admin route groups | Translate member guards and routes into Flutter navigation |
| `apps/web/app/lib/queries` | Supabase reads, RPC calls and Fastify mutations | Primary reference for Dart repository contracts |
| `apps/web/app/lib/realtime` | Inbox/thread updates, typing and last-seen heartbeat | Port with explicit foreground/background lifecycle handling |
| `apps/api` | Fastify, bearer authentication, privileged commands, Stripe and Resend | Reuse; extend only for identified mobile needs |
| `packages/shared` | Zod validation, database types, profile options, countries and consent constants | Produce equivalent Dart contracts and parity fixtures |
| `supabase/migrations` | Schema, RLS, functions, grants and Storage rules | Authoritative history; inspect final migrations rather than assuming original definitions still apply |
| `packages/shared/src/types/db.ts` | Generated table and RPC types | Starting point for DTOs; verify against migrations and response fixtures |
| `scripts/migration` | Legacy monolith data migration | No role in adding this mobile client |
| `mobile` | Empty at review time | Flutter application and this plan |

The root npm workspaces include `apps/*` and `packages/*`; Flutter in `mobile/` should have its own `pubspec.yaml`, lockfile and CI commands. Root `npm run build` will continue to build only web/API unless explicitly extended.

## 3. Backend architecture to preserve

```mermaid
flowchart LR
  UI[Flutter screens] --> R[Dart repositories]
  R --> S[Supabase Auth and PostgREST RPCs]
  R --> RT[Supabase Realtime]
  R --> ST[Private Supabase Storage signed URLs]
  R --> API[Fastify API with member bearer token]
  S --> DB[(Existing PostgreSQL and RLS)]
  API --> DB
  API --> P[Photo processing and Storage]
  API --> E[Resend email]
  API --> B[Stripe web billing]
```

There are two intentional client paths: Supabase for permitted reads/client writes and RPCs, and Fastify for privileged commands. Do not introduce a parallel mobile backend or route every existing read through a new API without a concrete reason.

Only the Supabase URL, publishable key and API base URL belong in the app configuration. Fastify retains secret Supabase credentials, Stripe and Resend keys. Mobile configuration is public even when supplied through `--dart-define`.

## 4. Data model and Dart mapping

### Identity and member profile

`auth.users.id` identifies an account. `profiles.id` identifies a dating profile, while `profiles.user_id` links it to the account. These IDs must not be interchanged: chat, photo access, favorites and ignores use profile IDs; account operations use the authenticated user.

| Entity | Important fields and relationships | Dart handling |
| --- | --- | --- |
| `profiles` | Identity, nickname, gender, birthdate; commune/country; biography; physical, education, employment, family, lifestyle, language and religious attributes | Separate `MyProfile`, `ProfileEditInput`, `ProfileDetail` and `DiscoveryProfile` models |
| Profile moderation | `moderation_status`, moderator metadata, `deleted_at` | Support pending, approved, rejected and disabled; never expose protected fields in edit payloads |
| Profile text review | `bio`, `looking_for`, pending counterparts and `text_review_version` | Show approved text separately from submitted pending changes |
| Sensitive-data consent | Boolean, timestamp and version | Mirror explicit consent and renewal; server records evidence |
| Member preferences | `show_online_status`, email notifications/cooldown, `last_seen_at` | Independent settings state; preserve server privacy decisions |
| `regions`, `departments`, `communes_fr` | Region → department → commune, selected with INSEE code | Small location DTOs; query commune autocomplete rather than downloading the whole dataset |
| Country references | Origins use `origin_country_codes`, an array of up to 10 two-character codes, with labels in shared constants | Keep stored codes stable and localize display labels; the scalar `origin_country_code` is retained only for older clients |

Use the RPC projections for other members. They intentionally return age instead of birthdate and restrict fields and photos. Fetching raw `profiles` rows as a substitute would bypass the intended presentation contract and may be denied by RLS.

### Photos and private access

| Entity | Relationship and state | Mobile behavior |
| --- | --- | --- |
| `profile_photos` | Many photos per profile; `storage_key`, `position`, moderation and visibility | Owner manager with upload, deletion, visibility and moderation status |
| `photo_access` | Owner/viewer profile pair, request/grant status | Request, approve and withdraw access using existing RPCs |
| Storage bucket `profile-photos` | `<profile_id>/<photo_id>/thumb.webp` and `display.webp` | Batch signed URL creation; use thumbnail for lists and display image for detail |

The current upload API allows 10 photos and one file per request, up to 12 MiB. Its error copy lists JPEG, PNG and WebP. iPhone HEIC input needs a device test and conversion to a supported format when necessary. Keep metadata removal and final image processing on the server. New photos default to private under the current migrations.

The web client signs URLs for 10 minutes and refreshes after 8 minutes. Preserve this behavior. Revocation prevents new signatures but cannot invalidate already issued URLs immediately. Prefer memory-only private image caching initially; clear images and signed URLs on logout/identity changes and invalidate them on access changes. Disk caching must never silently extend access beyond the intended lifetime.

### Messaging and relationships

| Entity | Relationship and state | Mobile handling |
| --- | --- | --- |
| `conversations` | Two profile participants plus last-message projection | `ConversationSummary` from `get_my_conversations`; use returned conversation ID |
| `messages` | Conversation, sender/recipient profile IDs, text, read flag, timestamps | Immutable message model; deduplicate REST response and Realtime insert by message ID |
| `profile_favorites` | Directional member-to-member favorite | Favorites list and add/remove actions |
| `profile_ignores` | Directional ignore relation | Hide ignored members in discovery/inbox and suppress notifications |
| `reports` | Reporter, profile/message content reference, reason and review state | Submit existing report payloads through Fastify |

Important existing behavior: mutual blocking was retired by `20260808130000_retire_mutual_block.sql`. The current “Bloquer” and “Ignorer” actions both hide a member in one direction; the ignored member can still view the profile and send messages. Do not document or implement this as a server-enforced mutual block. Decide whether this is acceptable for mobile safety flows before public release; stronger blocking requires coordinated backend and web changes.

### Subscriptions and operational data

| Entity | Purpose | Scope |
| --- | --- | --- |
| `subscription_products` | Enabled products, audience, prices, trial period and Stripe identifiers | Read applicable product; preserve free-launch behavior |
| `user_subscriptions` | Account subscription status, period and cancellation data | Read server-projected entitlement; never grant access from client payment success |
| `subscription_consents` | Versioned checkout consent evidence tied to Stripe checkout | Existing web checkout contract; store purchases need their own evidence design |
| `user_roles` | Admin/moderator role assignments | Keep administration on web for first release |
| `gdpr_requests` | Export/deletion processing records | Trigger server operations from settings |
| `admin_audit_log`, `webhook_events`, `message_email_claims` | Auditing, payment event processing and email cooldown coordination | Server/admin implementation details, no mobile mutation access |

The existing subscription schema is Stripe-specific, including required Stripe customer/subscription identifiers. Do not put Apple/Google identifiers into these columns. If native purchases are needed, add provider-aware purchase records and one shared server entitlement calculation, updating `has_active_dating_subscription` and all consumers together.

Discovery uses any-match within selected origins and within selected languages, combined with AND between the groups. Empty arrays disable that group. Use `p_origin_country_codes` and `p_languages_spoken`; the legacy scalar country argument remains supported for older callers.

### Serialization and validation rules

- Keep snake_case JSON mapping explicit. UUIDs and geographic/country codes are strings. Parse timestamps as UTC and render in the device locale; treat birthdate as a calendar date, avoiding timezone shifts.
- Preserve null versus false versus empty collections. RPC output nullability must be tested against real fixtures; generated TypeScript signatures alone are insufficient evidence of runtime non-null values.
- Parse textual states with an unknown fallback so a backend addition cannot crash older mobile releases.
- Mirror `packages/shared/src/validation`: nickname 2–50 characters, minimum age 18, biography/looking-for up to 1,000 characters, up to 20 interests and 10 languages, height 100–250 cm, weight 30–300 kg. Messages are trimmed, nonempty and up to 1,000 characters.
- Port profile options, the fixed language catalog in `constants/languages.ts`, and consent wording from shared constants without translating stored values. Languages store stable catalog codes; display French labels and preserve/remove older unmatched free-text values without offering arbitrary new entries. Current sensitive-data consent version is `2026-11-15`; keep wording/version changes coordinated across web, SQL and mobile.
- Add representative JSON fixtures and validation parity cases. Consider exporting language-neutral option/consent JSON from the existing package rather than maintaining independent copies long term.

## 5. Existing integration contracts

| Feature | Existing interface | Implementation notes |
| --- | --- | --- |
| Authentication | Supabase `signInWithOtp`, session/auth events | Web and mobile: emailed OTP entry and verification; same Supabase sessions |
| Own profile | `profiles` owner select/upsert | Use `user_id` conflict key; allowlist writable fields |
| Profile text | `submit_profile_texts(p_bio, p_looking_for)` | Separate from ordinary profile updates |
| Consent | `record_special_category_consent(p_version)` | Record only after explicit user action; server writes time/version |
| Discovery | `search_profiles` | Gender, location, multiple origins, multiple languages, goal and age filters; offset pagination, web default 24 and validation max 48 |
| Member detail | `get_profile_detail(p_profile_id)` | Respect restricted fields, private photo count and access status |
| Favorites/ignores | `get_my_favorites`, `get_my_ignored_profiles`; permitted relation inserts/deletes | Invalidate discovery, inbox and detail state after changes |
| Private access | `get_my_photo_access`, `request_photo_access`, `set_photo_access` | Web polls owner list every 60 seconds; initially poll while foregrounded |
| Upload/delete | `POST /photos` multipart; `DELETE /photos/:id` | Existing Fastify photo processing; no direct Storage uploads |
| Visibility | Permitted `profile_photos` update | Update visibility only, respecting column grants |
| Inbox | `get_my_conversations` | Provides unread counts and the other member's permitted last-seen/photo information |
| Message history | `messages` select by conversation | 30 rows/page, ordered descending by `(created_at, id)`; reverse for display |
| Send | `POST /messages` with `recipientProfileId`, `content` | Server creates/finds conversation and checks authorization/entitlement |
| Read receipts | Permitted `messages.is_read` updates | Restrict to received unread messages in visible active conversation |
| Report | `POST /reports` | `contentType`, `contentId`, `reason`, optional description |
| Subscription | Applicable enabled products and own subscription read | Server remains authority on access; no applicable product supports free launch |
| Web billing | `POST /stripe/checkout`, `POST /stripe/portal` | Existing URLs return to web settings; not a ready-made mobile billing flow |
| Export/delete | `POST /gdpr/export`, `POST /gdpr/delete` | Export JSON with native save/share UI; clear session only after confirmed deletion success |

Fastify requests attach the current access token as `Authorization: Bearer …`. Send JSON content type only with JSON bodies and let the HTTP client generate multipart boundaries. Preserve structured status/error information rather than reducing everything to a generic network failure. Handle validation, authorization, conflicts, rate limits and server errors distinctly. Do not blindly retry message sends, uploads, account deletion or purchases: a lost response may follow a completed operation. Message send currently has no client idempotency key.

Profile save currently involves upsert (including `origin_country_codes` and normalized `languages_spoken`) → optional consent RPC → text submission → pending-state reload. These are separate operations, so show partial failure honestly and reload authoritative state before retrying. An atomic server command could be added later if this becomes a recurring UX problem.

## 6. Proposed Flutter structure

Use feature modules with repositories, typed data models and presentation controllers. Keep widgets free of network calls. This follows the separation of UI and data layers in [Flutter's architecture guidance](https://docs.flutter.dev/app-architecture/guide).

```text
mobile/
  FLUTTER_IMPLEMENTATION_PLAN.md
  pubspec.yaml
  pubspec.lock
  analysis_options.yaml
  l10n.yaml
  android/
  ios/
  lib/
    main.dart
    app/
      app.dart
      router.dart
      bootstrap.dart
      preferences/
        app_preferences.dart
        preferences_controller.dart
        preferences_repository.dart
      theme/
        app_theme.dart
        app_colors.dart
        app_theme_extensions.dart
      l10n/
        app_fr.arb
        app_en.arb
        app_ar.arb
        generated/
    core/
      config/
      auth/
      network/
      errors/
      lifecycle/
      widgets/
    features/
      authentication/
      onboarding/
      discovery/
      profiles/
      photos/
      messaging/
      favorites/
      safety/
      subscriptions/
      settings/
  test/
    fixtures/
    models/
    repositories/
    widgets/
  integration_test/
```

Within substantial features use `data/` for DTOs/repositories and `presentation/` for screens/controllers. Introduce a domain/use-case layer only for multi-repository workflows that warrant it; avoid boilerplate for simple reads.

Proposed tooling: `supabase_flutter` for existing backend services, Riverpod for dependency injection and asynchronous state, `go_router` for guarded navigation, and immutable JSON models using `json_serializable` with Freezed where useful. Use one HTTP client for Fastify, plus image picker, platform link handling and secure credential storage as required. These are implementation choices, not existing dependencies; verify supported SDK/platform versions when scaffolding, pin a Flutter SDK and commit the resolved lockfile. Flutter's [architecture recommendations](https://docs.flutter.dev/app-architecture/recommendations) discuss repository separation, testing and routing.

Use dev/staging/production configuration with Supabase URL, publishable key and API URL. Never point automated integration tests at production. Android emulator, iOS simulator and physical devices need different local API networking configuration; `localhost` on a phone does not reach the developer machine.

## 7. Native screens and navigation

| Web behavior | Flutter screen/flow |
| --- | --- |
| Home and login | Welcome, email entry, code entry, resend/change-email and invalid/expired-code states |
| `/profile/me` | Profile onboarding/edit sections, completion indicator and photo manager |
| `/verification` | Pending/rejected/disabled profile explanation and refresh |
| `/discover` | Paginated cards, filter sheet and profile detail navigation |
| `/profile/:id` | Member detail, favorites, report/ignore, private photo request |
| `/messages` and `/messages/:profileId` | Inbox and dedicated chat; resolve peer profile to conversation |
| Favorites and photo-access components | Dedicated list/management screens accessible from member navigation |
| `/settings` | Interface language, light/dark/system appearance, privacy/presence, email preferences, subscription status, ignored members, export, deletion and logout |
| Public legal routes | Terms, privacy and legal information accessible before authentication |
| `/admin/*` | Retain web administration for initial scope |

Suggested primary tabs: Discover, Messages and My profile, with favorites and settings reachable from those screens. Reuse brand colors and typography intent, localize the existing French copy, and adapt layouts to safe areas, keyboard insets, platform back gestures, text scaling and screen readers. Use native scrolling and image selection rather than embedding the SPA in a WebView.

Resolve guards in order: session loading → signed out → missing profile → moderation state → approved workspace. Profile editing, legal information, export and deletion remain reachable without approval. Guard errors require a retry state, not a redirect to onboarding. Recheck profile/entitlement after resume and relevant mutations; UI guards do not replace RLS/API enforcement.

## 8. Mobile-specific work

### Localization and interface languages

Multiple interface languages are a core requirement. Keep interface locale separate from the profile's `languages_spoken` and from discovery language filters: changing the app language must never change a member's profile or search criteria. Store stable country/language/option codes and translate their labels at presentation time.

The initial implementation includes French (`fr`), English (`en`) and Arabic (`ar`), with French fallback. All three are included in UI tests; translations still need product review before public release. Build the translation infrastructure immediately so adding another reviewed locale does not require restructuring screens. Arabic is included in the proposed set to exercise right-to-left support from the start.

Use Flutter's generated localization classes, ARB resources and `l10n.yaml`, following the [Flutter internationalization guide](https://docs.flutter.dev/ui/internationalization). Configure the generated output location explicitly and select the SDK-compatible localization delegates when pinning Flutter. Route all UI strings through localization resources: titles, controls, empty states, errors, validation, accessibility labels, counts, dates, age labels and relative timestamps. Use named placeholders and ICU plural rules rather than concatenating translated fragments.

Provide a language selector before login and in settings, with a “System” choice and language names readable in their own language. Resolve locale in this order: explicit supported selection → device's preferred supported locales → French fallback. A system selection follows device changes; a manual selection remains stable until changed. Apply a language switch immediately without recreating the router, losing the active conversation or discarding unsaved form values.

Use directional padding/alignment and leading/trailing icons so RTL layouts mirror correctly. Keep email addresses and OTP input readable in LTR contexts; render mixed-direction chat content according to its text rather than forcing every message to the interface direction. Bundle fonts with the required Latin/Arabic glyph coverage and check line heights, truncation, keyboard behavior and screen readers. Format displayed numbers, dates and prices for the selected locale while preserving calendar birthdates and UTC transport timestamps. Do not automatically translate member biographies or messages.

Backend errors currently include human-readable French text. Map existing stable statuses/error identifiers to localized client messages; where a status covers several business errors, add stable machine-readable error codes in Fastify without removing the current `error` field used by web. Avoid depending on exact French wording as a long-term contract. Retain a localized generic fallback for unknown errors.

Email OTP, Resend notifications, push notifications and legal/consent copy need an explicit translation path too. The current shared Supabase email template and existing email renderer do not automatically follow Flutter's locale. Keep current delivery working while adding server-controlled locale selection and fallback through a supported template/hook strategy, with any privileged mail operations remaining server-side. Do not claim localized email delivery until tested end to end. Push delivery should use the recipient/device locale and generic notification text. Legal and consent translations require reviewed wording tied to the existing document/consent versions; preserve the authoritative text and record the actual version accepted.

### Shared themes and dark mode

Support `ThemeMode.system`, `ThemeMode.light` and `ThemeMode.dark`, with System as the default. At the application root, supply shared light and dark `ThemeData` through `theme`, `darkTheme` and `themeMode`; see Flutter's [theme mode reference](https://api.flutter.dev/flutter/material/MaterialApp/themeMode.html). A system preference responds to OS appearance changes, including after app resume, while an explicit light/dark selection overrides the OS.

Use the existing web Zellige palette in `apps/web/app/app.css` and behavior in `apps/web/app/lib/theme.tsx` as the brand reference: warm ivory/petrol/brass for light mode and the existing petrol-tinted dark surfaces. Define semantic colors, typography, spacing, radii, borders and component themes centrally. Use `ColorScheme` plus `ThemeExtension` for app-specific roles such as chat bubbles, moderation badges and photo placeholders. Screens consume semantic tokens instead of choosing their own hardcoded colors.

Theme all major states: navigation, sheets/dialogs, text fields, pickers, loading/empty/error views, chat/read indicators, photo controls and subscription screens. Coordinate status/navigation bar icon brightness and native splash backgrounds with appearance; restore the saved preference before the main UI renders to minimize a wrong-theme flash. Do not invert member photos or apply forced colors to images.

Check text, icon, focus and control contrast independently in both themes; keep decorative brass distinct from readable accent text, as the web palette already does. Preserve visible selected/disabled/error states, large-text layouts and screen-reader labels in every locale. Theme or locale changes must keep the active route, auth session and in-progress form/chat state intact.

### App preferences and persistence

Maintain one app-level preferences controller and repository for `localePreference` (System or a supported locale) and `themePreference` (System/Light/Dark). Persist these non-sensitive device preferences locally, load them during bootstrap, and validate/fall back safely if a stored value is no longer supported. Keep them available before authentication and preserve them across logout; clear member caches separately. Preferences and feature controllers must not create duplicate Supabase clients, routers or realtime subscriptions on a visual change.

Local device preferences require no new profile columns or database migration. Cross-device preference sync is a future extension if requested; it would need an explicit account-settings contract. Keep locale and theme independent: users can use any supported language in either appearance mode.

### Email OTP login and credential lifecycle

Decision: use emailed verification codes (OTP) as the primary Flutter login method. Keep Supabase Auth and the existing bearer-token session/API architecture. This changes how users prove email ownership, not the account model or API authorization.

Request the email with `supabase.auth.signInWithOtp(email: email)`, then verify the entered code with `supabase.auth.verifyOTP(email: email, token: code, type: OtpType.email)`. Supabase supplies the authenticated session after successful verification. See [passwordless email authentication](https://supabase.com/docs/guides/auth/auth-email-passwordless) and the [Flutter verification reference](https://supabase.com/docs/reference/dart/auth-verifyotp).

Decision: standardize web and mobile on OTP-only email authentication. Both request a code and verify it with type `email`. The shared Supabase Magic Link and Confirm Signup templates use `{{ .Token }}` without `{{ .ConfirmationURL }}` or a token-bearing URL. Supabase's template name remains `magic_link` even though delivery is code-only. The web now has code entry, resend cooldown, email correction and provider-error handling; it disables automatic URL-session detection and routes the legacy `/auth/verify` URL to fresh-code login with a safe internal redirect. Existing persisted sessions remain valid. Local template files/configuration are updated; apply the same content to both hosted templates during rollout. Both clients accept 6–10 digits and delegate exact-code validation to Supabase; only resend UI settings need to match the server cooldown. No hosted Auth configuration was modified by these source changes.

Build email entry → code entry → session resolution → guarded destination. Support paste/autofill where available, resend cooldown, changing the email address, invalid/expired/reused codes and clear loading/error states. Align code length, expiry and resend behavior with the configured Supabase settings; do not assume defaults. Enforce verification/rate limits through Supabase, not only UI timers. Match the web's account-creation policy so existing users retain the same identity and new members enter onboarding.

OTP login does not require an authentication deep-link callback. Keep App Links/Universal Links as separate work for shared profiles, notification navigation or other future links. Test reading the code on another device, backgrounding to open email, process restart, resend, expiry, failed attempts, session restore and refresh. Audit the SDK persistence adapter and use OS-protected storage for credentials; never log OTPs or session tokens. On identity changes cancel subscriptions, discard member state and clear image caches before rendering the next account.

### Realtime and connectivity

Port message inserts, inbox updates and read-status refresh behavior from the web hooks. Deduplicate HTTP/Realtime delivery, preserve ordering and reconcile after reconnect because Realtime is not a durable delivery queue. Use the existing `(created_at, id)` cursor predicate to avoid dropping messages with equal timestamps.

The web typing channel uses `presence:conversation:<id>` with the profile ID as key, a two-second send throttle and three-second inactivity clear. Audit channel membership authorization before porting it: knowing a topic name must not authorize sensitive presence access. If private authorized channels need backend work, defer typing rather than treating it as an authorization control.

Last-seen presence uses a foreground heartbeat every 60 seconds and a 120-second online threshold, with server-side reciprocal visibility. Stop timers and typing when inactive; resume with fresh reads and reconnect subscriptions. Do not claim online status based solely on a socket connection. Start with memory caching and retry controls; defer persistent chat history and an offline send queue until retention and idempotency are designed.

### Push notifications

Push is a proposed addition: the current implementation sends email notifications, not a mobile push pipeline. Foreground Realtime does not provide background delivery guarantees.

After core parity, add authenticated device-token registration/revocation, per-device tokens and preferences, and server delivery through FCM/APNs. Use a durable outbox or equivalent retryable worker so delivery is not dependent on a running client. Handle token rotation, multiple devices, duplicate events, logout and account deletion. Respect ignores and preferences; default lock-screen copy to a generic new-message notice. A tap carries only identifiers and re-fetches authorized content after login. Keep notification permission optional and request it in context.

### Billing and release constraints

Do not copy the web Stripe checkout button into the store app by default. Apple and Google have rules for digital subscriptions, with region/program exceptions; choose the distribution and billing model before implementation. Consult the current [Apple review guidelines](https://developer.apple.com/app-store/review/guidelines/) and [Google Play payments policy](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en) for the actual target markets.

For native purchases, implement server verification, account binding, restore, renewal/cancellation/refund notifications, idempotent event handling and shared entitlements. Avoid duplicate web/store subscriptions. Generalize deletion and billing-management flows to account for provider-specific cancellation behavior. Web Stripe remains supported for web customers. If an allowed external checkout route is selected, replace hardcoded web return destinations with server-allowlisted return targets and still verify entitlements on return. A free-launch test build can validate core flows, but does not settle public store billing requirements.

Review user-generated-content reporting/blocking behavior, privacy disclosures, age eligibility, account deletion and reviewer login access before submission. The current directional ignore behavior deserves an explicit product decision. Store distribution is a separate acceptance milestone from a working internal build.

## 9. Delivery sequence and acceptance criteria

| Phase | Deliverable | Completion evidence |
| --- | --- | --- |
| 1. Foundation | Flutter scaffold, environments, ARB localization, RTL-capable layouts, shared light/dark themes, persisted app preferences, routing, auth, API wrapper and typed core DTOs | Physical Android/iOS OTP login; locale/theme switch without state loss; session and preferences survive restart; authenticated read/API call |
| 2. Onboarding | Complete profile form, geography, consent/reconsent, moderation states and photos | New account can submit profile; existing member can edit; pending text remains separate; private access enforced |
| 3. Discovery | Filters, paginated results, member detail, favorites, ignore and reporting | Compare web/mobile results for the same seeded users; verify denied/unapproved cases |
| 4. Messaging | Inbox, history cursor, send/read state, reconnect and lifecycle | Two accounts across web/mobile exchange messages; no duplicate display; equal-timestamp pagination works |
| 5. Settings | Interface language/appearance controls and member preferences, photo grants/revocation, legal screens, data export and deletion | Native export opens/saves correctly; confirmed deletion clears local data; denied deletion does not falsely report success |
| 6. Billing | Chosen store/distribution flow and server entitlement extensions if needed | Sandbox purchase, restore, renewal/cancellation/refund and existing web subscriber scenarios pass |
| 7. Notifications | Optional device registration and durable delivery pipeline | Foreground/background/terminated delivery, token rotation, ignore filtering and logout tested |
| 8. Release | Translation completeness, RTL, both appearance modes, accessibility, lifecycle, performance and store packaging | Staging beta on both platforms; approved locale/theme matrix; reviewer access, signed artifacts and verified release disclosures |

Do not estimate a fixed delivery date until the billing approach, blocking semantics, app IDs/link domain, push scope, initial interface locales/translation ownership and visual parity requirements are settled. Phases 1–5 define the core parity build; paid store release depends on phase 6, while push can be delivered separately if agreed.

### Deferred: native audio/video calls

Decision recorded 12 December 2026: park calling until the core native implementation is complete. This is a future increment, not a dependency of the current roadmap. No calling SDK, service configuration or backend changes have been implemented.

- Scope: one-to-one audio/video from an existing conversation, on native iOS and Android only. Both participants must have the app open in the foreground and be online. Web calling, background/terminated incoming calls, native system call integration and call push notifications are outside this first version.
- UI: compact audio/video actions in chat; incoming accept/decline dialog; hang up, mute, speaker, camera enable/disable and camera switching. Handle permissions, busy/unavailable peers, unanswered timeout, connection failure and cleanup when an app leaves the foreground.
- Availability: use authenticated foreground presence with expiry; a recent `last_seen_at` value alone does not mean someone can receive a call. Recheck availability when starting a call and handle peers going offline during setup.
- Media: `flutter_webrtc` for direct peer-to-peer audio/video. Use Supabase Realtime for call invitations and WebRTC offer/answer/ICE signaling, with participant authorization. Reuse member eligibility and ignore rules; enforce authorization on the backend, not only through button visibility.
- Connectivity fallback: use **Cloudflare Realtime managed TURN**, avoiding a self-hosted relay. Attempt direct connectivity and relay through TURN when necessary. The backend issues short-lived TURN credentials only to authorized participants; provider secrets stay on the server. TURN relays encrypted media; it does not replace signaling or call state.
- Cost reference: Cloudflare's published TURN egress rate checked on 12 December 2026 is USD 0.05/GB. Verify current pricing and allowances before enabling the service; relay usage determines TURN bandwidth cost.
- Acceptance: test two real devices, iOS/Android interoperability, microphone/camera denial, foreground presence expiry, simultaneous calls, decline/timeout, foreground departure, network loss and forced TURN relay. Confirm unauthorized users cannot join signaling or obtain TURN credentials. No media recording is planned.

References: [Flutter WebRTC](https://flutter-webrtc.org/docs/docs/), [Cloudflare TURN](https://developers.cloudflare.com/realtime/turn/), [temporary TURN credentials](https://developers.cloudflare.com/realtime/turn/generate-credentials/), [Cloudflare pricing](https://developers.cloudflare.com/realtime/sfu/pricing/).

Resume the core native roadmap first: finish cross-account private-photo request/grant checks using **approved** private photos (pending moderation photos are intentionally excluded from the member gallery), then validate the implemented favorites and ignore/report actions and verify the implemented account settings, data export and deletion on staging devices.

## 10. Verification and repository workflow

- Unit/contract checks: nullable DTO parsing, date handling, validation parity, profile payload allowlists, pagination cursors, message merge behavior and status/error mapping.
- Localization/theme checks: translation key/placeholder parity, plural rules, locale fallback, preference persistence and system changes. Test each shipped locale in light and dark mode, plus system mode; cover RTL and mixed-direction text where applicable. Check login, profile form, discovery, chat, settings and dialogs at large text sizes, including live switches with unsaved edits. CI generates localization resources and fails on missing translations for release locales.
- Widget checks: route guards, consent/reconsent, pending text, private photo placeholders, send failure recovery, empty/error states and accessible forms.
- Integration checks against isolated staging accounts: cross-account access denial, approved-profile restrictions, subscription/free-launch rules, photo revocation, reports, ignored members and account deletion.
- Device checks: email OTP entry/resend/session restore, camera/library permissions, HEIC input, background/resume, weak connectivity, keyboard/back behavior and large text.
- Reuse existing API tests in `apps/api/test` when backend contracts change. Extend tests for provider entitlements/push only when those additions are implemented.
- CI should run formatting verification, `flutter analyze`, `flutter test` and an Android build. Use a macOS runner and protected signing credentials for iOS builds. Run meaningful device integration tests in staging before release.
- Keep SQL changes in `supabase/migrations`. Deploy additive backend changes before mobile consumers; account for older mobile versions remaining installed and keep the web app compatible.

## 11. Source map for implementation

Read these paths before implementing their Flutter equivalent:

- Structure and route gates: `README.md`, `apps/web/app/routes.ts`, `apps/web/app/lib/auth/RequireAuth.tsx`, `RequireApproved.tsx` and `useClearCacheOnIdentityChange.ts`.
- Appearance and localization: `apps/web/app/app.css`, `apps/web/app/lib/theme.tsx`, shared option/country/language labels, and the proposed `mobile/lib/app/l10n/`, `theme/` and `preferences/` modules.
- Models and validation: `packages/shared/src/types/db.ts`, `packages/shared/src/validation/`, `packages/shared/src/constants/`, and the final applicable SQL migrations.
- Profile updates: `apps/web/app/lib/queries/useUpsertProfile.ts`, `useConsent.ts`, plus `20261116100000_profile_text_review.sql` and `20261118090000_special_category_consent_version.sql`.
- Photos: `apps/api/src/routes/photos.ts`, `apps/api/src/lib/photos/`, `apps/web/app/lib/photo-urls.tsx`, `usePhotos.ts` and `usePhotoAccess.ts`.
- Messaging: `apps/api/src/routes/messages.ts`, `apps/web/app/lib/queries/useConversationMessages.ts`, `useSendMessage.ts`, `useMarkAsRead.ts`, and `apps/web/app/lib/realtime/`.
- Ignore behavior: `20260808130000_retire_mutual_block.sql` and `apps/web/app/lib/queries/useIgnoreActions.ts`.
- Billing and privacy: `apps/api/src/routes/stripe.ts`, `gdpr.ts`, `apps/web/app/lib/queries/useSubscription.ts` and `useGdpr.ts`.
- Authorization regressions: `apps/api/test/authz.test.ts`, `conversation-access.test.ts`, `photos.test.ts`, `special-category-consent.test.ts` and `account-deletion-hardening.test.ts`.

This review covers checked-in source and migrations, not the live hosted schema, production settings or installed-device behavior. Confirm deployment parity at the integration milestone. The phase 1 source foundation, complete profile editing and initial discovery/detail screens are implemented. The profile completion increment includes all shared editable profile attributes, nullable values, localized shared option catalogs, accent-normalized commune typeahead, validation navigation and authorized detail display. The My profile tab now displays saved owner data, with a separate edit route and a fixed completion reminder below 90%; owners can view their pending texts/photos without broadening discovery permissions. Member detail groups attributes into responsive section cards; a guarded full-screen gallery supports photo paging, pinch/double-tap zoom, accessible controls and signed-URL refresh. User-confirmed OTP login works on web and mobile. Physical-device session checks and live profile-save parity remain integration checks. The edit form now has fixed saving controls without member navigation, plus native camera/library upload, deletion and visibility editing with moderation labels. Messaging now includes an inbox, unread badges, paginated chat, API sends, realtime inserts/read receipts, visible-message read marking, reconnect reconciliation and session cleanup. Staging verification with two accounts across web/mobile remains pending; typing indicators are deferred until channel membership authorization is reviewed. Private-photo access now includes requester state, pending/granted owner management, confirmed chat sharing/revocation and cache refresh on mutations/resume. Denied/revoked requests retain the backend's pending presentation to requesters. Cross-account staging verification remains pending; existing signed URLs retain their server-defined lifetime after revocation. Favorites and ignore/undo management are implemented, together with profile and received-message reports through the existing API. Ignore retains the directional web behavior and reporting does not automatically ignore a member. Cross-account staging verification remains pending. Account privacy and message-email preferences, native JSON export sharing, and confirmed account deletion are implemented through the existing owner settings and GDPR APIs. Deletion failures retain the session; successful deletion clears local session/account caches. Native sharing and cross-account staging verification remain pending. Billing, push and store release remain subsequent milestones. No database migration or backend changes are needed for this increment.

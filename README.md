# Buy From Lango Marketplace

Buy From Lango is a Flutter marketplace connecting buyers and sellers in the
Lango region. Users can discover agricultural listings, post products, respond
to bulk demand, and communicate with other marketplace participants. Supabase
provides the app's backend services.

## What the app includes

- Browse, search, and view product listings, with market insights and product
  details.
- Post and manage listings; save listings and update a profile.
- Submit and view bulk demands.
- Chat about listings, including supported media, reactions, and inbox
  preferences.
- View product comments and ratings.
- Read in-app help, Android and SMS guides, privacy information, and contact
  details.
- Register using the SMS service or Google, then sign in with a verified phone number and four-digit PIN.

The app's primary navigation is Marketplace, Post, Chats, and Profile.

## Tech stack

- Flutter and Dart (`pubspec.yaml` requires Dart `^3.9.2`).
- Supabase Auth, Postgres, Storage, Edge Functions, and Realtime.
- Provider for app state management.
- Shared Preferences for local session preferences and offline chat state.
- Supabase Row-Level Security (RLS) for backend authorization.

## App architecture

The app follows a provider/repository structure:

1. `lib/screens/` renders user-facing flows and dispatches actions.
2. `lib/providers/` coordinates loading, authentication, connectivity,
   navigation, settings, and marketplace state.
3. `lib/services/` performs Supabase operations for chat, comments, and ratings.
4. `lib/models/` defines the data structures exchanged with the UI.
5. `lib/core/theme/` and `lib/widgets/` provide shared visual tokens and
   reusable components.

Supabase is initialized once in `lib/main.dart`. Provider state is installed at
the root of `MaterialApp`, while public app settings are loaded and refreshed
through Supabase Realtime.

### Main user flows

- **Splash and authentication:** restore a verified session, support phone/PIN
  sign-in, and automatically sign out after inactivity.
- **Marketplace:** browse listings, search and filter the market, open listing
  details, save items, and share marketplace screenshots.
- **Listing management:** publish, edit, and remove listings, and view the
  seller's own catalog.
- **Chats:** open product conversations, exchange text or media, add reactions,
  archive or hide chats, and receive Realtime updates.
- **Bulk demand:** post, browse, and contact buyers with bulk purchasing needs.
- **Ratings and comments:** view public comments and listing rating summaries,
  with authenticated actions protected by backend policies.
- **Offline and SMS access:** use the offline screen and SMS guide when network
  access or internet-based app use is unavailable.

## Backend data model

The Supabase migrations create and evolve the marketplace schema. The main
database areas are:

- `products` and product image storage.
- `users` and verified phone profiles.
- `chat_conversations`, `chat_conversation_keys`, `chat_messages`, and inbox
  settings.
- Listing comments and public 1–5 star rating summaries.
- Bulk-demand listings and contact details.
- Market-price insights, supply units, and Lango location data.
- Public app settings for support contacts, SMS commands, FAQs, and guide text.
- SMS OTP delivery queue and auth SMS hook support.

Apply migrations from oldest to newest. Never execute only the chat migration
if the required earlier product, authentication, and profile migrations have
not also been applied.

## Authentication and security

The app uses Supabase phone authentication, Google OAuth, and a PIN login Edge Function flow.
For normal app access:

- Use the Sign In screen as the common entry point: continue with Google for existing Google users or first-time Google setup, or use phone and PIN for existing marketplace accounts. First-time Google setup collects a unique international phone number and a PIN.
- SMS registration remains available from the Sign In screen. After registering through the SMS gateway, return and sign in with the phone number and PIN.
- PIN recovery sends a one-time code to the account email; SMS is not used for PIN reset. Accounts without a verified email need support-assisted recovery.
- Use the Supabase publishable key in the Flutter client.
- Never expose a Supabase service-role key from the client.
- Keep service-role credentials on the trusted SMS gateway or server.
- Use normalized international phone numbers consistently.
- Store and verify PINs as server-side PBKDF2 hashes.
- Do not log OTP messages or SMS queue contents.
- Treat public `app_settings` as public configuration, never as secret storage.

Authenticated chat operations are verified through JWT phone claims and RLS.
Storage objects in `chat-media` are private and conversation participants are
authorized through database policies. The migration setup also documents
comment, rating, profile, and ownership restrictions.

## Get started

Install Flutter and the platform tools required by your target device, then
from the repository root run:

```shell
flutter doctor
flutter pub get
flutter run
```

The Flutter app initializes its Supabase client in `lib/main.dart`. The project
URL and client publishable key are configured in `lib/utils/constants.dart`.
Use only a Supabase publishable/anon key in the client; never put a
service-role key or other server secret in the app.

### Supabase setup

The app depends on the Supabase schema, authentication configuration, and
public app settings. Apply the SQL migrations in `supabase/migrations/` to the
project in order. Configure phone authentication and the SMS delivery hook,
then populate the public `app_settings` values used for SMS contacts, commands,
support, and help content.

For detailed backend configuration, verification steps, and SMS gateway
handling, see [`supabase/README.md`](supabase/README.md). The phone chat schema
and access-control design are documented in the migration files under
`supabase/migrations/`.

## Project layout

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | App initialization, Supabase client, providers, and root widget |
| `lib/screens/` | Authentication, marketplace, posting, chat, profile, and help screens |
| `lib/providers/` | Authentication, market, navigation, settings, and connectivity state |
| `lib/models/` | Product, chat, comment, and rating models |
| `lib/services/` | Repositories for chat, comments, and product ratings |
| `lib/widgets/` | Shared UI components |
| `lib/core/theme/` | App theme, colors, spacing, shadows, and typography |
| `lib/utils/` | Configuration, session, listing, and chat utilities |
| `supabase/migrations/` | Database schema, policies, functions, and seed changes |
| `assets/` | Branding, partner, slideshow, and default product images |
| `test/` | Flutter unit and widget tests |
| `.github/workflows/android.yml` | Android release build workflow |

## Development and tests

Run static analysis and the Flutter test suite from the project root:

```shell
flutter analyze
flutter test
```

The repository currently includes focused tests for widget behavior, models,
product cards and images, local chat storage, friendly chat errors, bulk
demand, user sessions, and the about screen.

Before submitting a database or authentication change, verify it with at least:

1. A buyer and seller account with different normalized phone numbers.
2. A listing owned by the seller account.
3. A chat opened by the buyer.
4. Separate Supabase sessions for both accounts.
5. Positive and negative RLS checks for reads and writes.

## Android releases

Android's application ID is `com.fasbec.buyfromlangoapp`. The app version and
Android version code are set by the `version` field in `pubspec.yaml`; increase
the build number after `+` for each Play Store upload that needs a new version
code.

Build release artifacts locally with:

```shell
flutter build apk --release
flutter build appbundle --release
```

Release builds require Android signing values in `android/key.properties` or
the corresponding environment variables. Do not commit signing credentials or
keystore files. The GitHub Actions workflow builds a signed APK and app bundle
on pushes and manual runs. It expects repository secrets named
`KEYSTORE_BASE64`, `KEY_ALIAS`, `KEY_PASSWORD`, and `KEYSTORE_PASSWORD`; the
uploaded workflow artifact is named `android-release`.

The repository includes Flutter platform folders for Android, iOS, web,
Windows, macOS, and Linux. The configured GitHub Actions release workflow
currently builds Android artifacts.

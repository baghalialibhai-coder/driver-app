# eTaxi Customer App

Flutter customer app for eTaxi — book rides, track drivers on a live map, manage trips, wallet, promos, and profile.

- **Package/Bundle ID**: `com.wrteam.etaxi`
- **Dart SDK**: `^3.9.0` (per `pubspec.yaml`)
- **Flutter SDK**: `3.41.9` (pinned via comment in `pubspec.yaml`)
- **State management / DI**: [GetX](https://pub.dev/packages/get)
- **Backend**: REST API (`https://etaxi.wrteam.me/api/`) + Firebase (Auth, Cloud Messaging, Core)

## Getting Started

### Prerequisites

- Flutter `3.41.9` (bundles a Dart SDK satisfying `^3.9.0`)
- JDK 17 (required for the Android build — see `android/app/build.gradle.kts`)
- Android Studio / Xcode for platform builds
- A Firebase project with `google-services.json` (Android) and `GoogleService-Info.plist` (iOS) — see `firebase.json`
- A Google Maps API key for Android and iOS

### Setup

1. Install dependencies:
   ```bash
   flutter pub get
   ```
2. Run the app:
   ```bash
   flutter run
   ```

> **Note:** Routes, place search and place details come from the backend (`user/route`, `user/places/*`), which calls Google with its own key. The only Google key in the app is the map key (see Firebase step 5 below).

### Firebase

To point the app at your own Firebase project:

1. Create/select a Firebase project in the [Firebase console](https://console.firebase.google.com/) and add Android (`com.wrteam.etaxi`) and iOS (`com.wrteam.etaxi`) apps to it.
2. Run `flutterfire configure` (requires the FlutterFire CLI) from the project root, or download the config files manually:
   - Android → `android/app/google-services.json`
   - iOS → `ios/Runner/GoogleService-Info.plist`
3. `flutterfire configure` also regenerates `lib/firebase_options.dart`; if you download the files manually, update that file to match instead.
4. Enable Firebase Auth, Cloud Messaging (FCM), and the sign-in providers used (Google/Apple sign-in) in the new project's console — Google Sign-In additionally needs your release keystore's SHA-1 registered (see below).
5. The Google Maps API key in `android/app/src/main/AndroidManifest.xml` (`com.google.android.geo.API_KEY` meta-data) and the iOS one in `ios/Runner/AppDelegate.swift` are hardcoded — update them too.

### Android release signing (`android/key.properties`, `android/app/keystore.jks`)

Unlike a typical Flutter template, **both debug and release build types share the `release` signing config** (`android/app/build.gradle.kts`), because Google Sign-In requires the app to always be signed with the same keystore whose SHA-1 is registered with Firebase. This means `flutter run` will fail, not just release builds, until this is set up:

1. Generate your own upload keystore:
   ```shell
   keytool -genkey -v -keystore android/app/keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias <your-alias>
   ```
2. Create `android/key.properties`:
   ```
   storePassword=<password>
   keyPassword=<password>
   keyAlias=<your-alias>
   ```
3. Register the keystore's SHA-1/SHA-256 fingerprints (`keytool -list -v -keystore android/app/keystore.jks`) in the Firebase console for Google Sign-In to work.
4. Keep `android/app/keystore.jks` and `android/key.properties` out of version control — losing or leaking the keystore means you can no longer publish updates to an existing Play Store listing.

### Android

- `minSdk 24`, `targetSdk 36`, `compileSdk 37`
- Application ID: `com.wrteam.etaxi`

### iOS

- Deployment target: `13.0`+
- Bundle identifier: `com.wrteam.etaxi`

## Project Structure

```
lib/
├── commons/              # Shared widgets and shared models/enums used across features
│   ├── models/
│   │   └── enums/
│   └── widgets/
├── core/                 # App-wide infrastructure
│   ├── api/              # API client, interceptors, response handling, API constants
│   ├── constants/        # App-wide constants, string keys, asset paths
│   ├── localization/     # AppTranslations (custom localization delegate)
│   ├── network/          # Connectivity info, socket channel
│   ├── notification/     # Firebase Cloud Messaging handling
│   ├── routes/           # Named routes / route generation
│   └── theme/            # App colors
├── features/             # Feature modules (each with controller/models/screens/repositories)
│   ├── auth/
│   ├── dashboard/
│   ├── home/
│   ├── onboarding/
│   ├── profile/
│   ├── splash/
│   ├── trip/
│   └── wallet/
└── utils/                # Preferences, validators, and misc helpers
    └── extensions/       # Dart/context extensions
```

Each feature module under `features/` follows the same layout: `controller/` (GetX controllers), `models/`, `screens/`, `repositories/` (API service classes), and `widgets/` (feature-local widgets, where present).

## Localization

Supported locales (via `flutter_localizations` + custom `AppTranslations`):

- English (`en_US`)
- Hindi (`hi_IN`)
- Arabic (`ar_AE`)
- Portuguese (`pt_PT`)
- Hebrew (`he_IL`)
- Russian (`ru_RU`)

## Testing

```bash
flutter test
```

## Additional Docs

- [SCREENS_README.md](SCREENS_README.md) — implementation notes for the search-driver, trip-details, and no-rides-available screens.

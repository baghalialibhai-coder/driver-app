# eTaxi Driver

Flutter driver app for the WRTeam eTaxi platform (rides, trip activity, wallet/earnings, incentives, account & document management).

- **App ID:** `com.wrteam.etaxidriver` (Android & iOS)
- **Flutter SDK:** `3.47.4` (stable)
- **Dart SDK:** `^3.9.0` (see `pubspec.yaml` → `environment.sdk`)
- **State/DI:** GetX (`get`), Provider
- **Backend:** REST API (see `lib/core/constants/api_constants.dart`) + WebSocket + Firebase (Auth, Messaging, Core)

## Prerequisites

- Flutter `3.47.4` (stable channel) installed and on your `PATH` — bundles a Dart SDK satisfying the `^3.9.0` constraint in `pubspec.yaml`
- Xcode (for iOS) with CocoaPods installed
- Android Studio / SDK (for Android) — its bundled JDK (17+) is what Gradle uses by default
- JDK 17+ to run Gradle (this project uses Gradle `9.7.1` + AGP `9.4.0`, both of which require it)

## Required configuration files

These files are **not** meant to be committed with real secrets — they currently exist in the working tree with real (shared/demo) values checked in. Before building for your own environment/release, replace each with your own:

| File | Purpose |
| --- | --- |
| `android/app/src/main/AndroidManifest.xml` / `ios/Runner/AppDelegate.swift` | Google Maps API key (hardcoded) |
| `android/app/google-services.json` | Firebase config for Android |
| `ios/Runner/GoogleService-Info.plist` | Firebase config for iOS |
| `lib/firebase_options.dart` | Firebase config for Dart/Flutter (generated alongside the two files above) |
| `android/key.properties` + the keystore it points to (`storeFile`) | Android release signing (`keyAlias`, `keyPassword`, `storeFile`, `storePassword`) |

### Firebase (`google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`)

To point the app at your own Firebase project:

1. Create/select a Firebase project in the [Firebase console](https://console.firebase.google.com/) and add Android (`com.wrteam.etaxidriver`) and iOS (`com.wrteam.etaxidriver`) apps to it.
2. Run `flutterfire configure` (requires the FlutterFire CLI) from the project root, or download the config files manually from the console:
   - Android → `android/app/google-services.json`
   - iOS → `ios/Runner/GoogleService-Info.plist`
3. `flutterfire configure` also regenerates `lib/firebase_options.dart`; if you download the files manually, update that file to match instead.
4. Firebase Auth, Cloud Messaging (FCM), and any sign-in providers used (Google/Apple sign-in) must be enabled in the new project's console.

### Google Maps API key

> **Note:** Routes, place search and place details come from the backend (`/driver/route`, `/driver/places/*`), which calls Google with its own key. The only Google key in the app is the map key.

1. Create/enable a **Maps SDK for Android** key and a **Maps SDK for iOS** key in the [Google Cloud Console](https://console.cloud.google.com/) (restrict each key to its platform + this app's package/bundle ID `com.wrteam.etaxidriver`).
2. Android: set the key in `android/app/src/main/AndroidManifest.xml` under the `com.google.android.geo.API_KEY` meta-data entry.
3. iOS: set the key in `ios/Runner/AppDelegate.swift` (`GMSServices.provideAPIKey("...")`).

### Android release signing (`android/key.properties`)

`android/key.properties` is read by `android/app/build.gradle.kts` to sign release builds and is not tracked in git. To build a release APK/AAB:

1. Generate your own upload keystore:
   ```shell
   keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias <your-alias>
   ```
2. Create `android/key.properties`:
   ```
   storePassword=<password>
   keyPassword=<password>
   keyAlias=<your-alias>
   storeFile=<path-to-your-keystore.jks>
   ```
3. Keep the keystore and `key.properties` out of version control — losing or leaking the keystore means you can no longer publish updates to an existing Play Store listing.

## Getting started

```shell
flutter pub get
flutter run
```

### iOS pods

```shell
cd ios
pod init
pod update
pod install
```

### Clean the pub cache

```shell
flutter clean
flutter pub cache clean
flutter pub get
```

### Repair the pub cache

```shell
flutter clean
flutter pub cache repair
flutter pub get
```

## Project structure

```
lib/
  core/                     # app-wide, not tied to any single feature
    api/                    # api client, interceptors, response handling, common_api_caller.dart
    constants/              # api_constants.dart (base URL + endpoints), assets.dart, app_string.dart, constants.dart
    localization/           # localization.dart
    network/                # connectivity (network_info.dart), socket_channel.dart
    notification/           # fcm_background_handler.dart, firebase_notification_new.dart
    routes/                 # navigation.dart, routes.dart
    theme/                  # app_colors.dart
  commons/
    models/
      enums/                # shared app-wide enums (enum.dart)
    widgets/                # shared UI widgets used across features
  features/                 # auth, home, trip_activity, wallet, incentive, account, help_center, onboarding, splash
    <feature>/
      controller/           # GetX controllers
      bindding/             # GetX bindings (auth only)
      models/               # feature data models
      screens/              # feature screens
      repositories/         # feature-specific API/service calls
      widgets/              # feature-specific widgets
  utils/                    # generic, app-wide helpers (validation, logging, preferences, location, api_params, mixins)
    extensions/             # context_extensions.dart
  main.dart
```

## API environment

The active API domain is set in `lib/core/constants/api_constants.dart` (`ApiConstants.domain`). Swap between stage/demo/production by editing that constant.

## Localization

Supported locales (via `flutter_localizations` + `lib/core/localization/localization.dart`):

- English (`en_US`)
- Hindi (`hi_IN`)
- Arabic (`ar_AE`)

## Testing

```shell
flutter test
```

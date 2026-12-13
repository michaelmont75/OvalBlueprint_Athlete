# OB Athlete

Separate Flutter app for OvalBlueprint athlete accounts.

## Features

- Athlete login using the existing athlete portal credentials
- Athlete-specific dashboard: profile, personal bests, goals, assigned plans/workouts, results
- Workout detail with athlete-specific target times
- Start/rest countdown timers using the existing timer behavior
- Firebase Cloud Messaging device registration and notification handling

## API

The app uses `https://ovalblueprint.com/api/v1` by default. Override at build time:

```bash
flutter run --dart-define=API_BASE_URL=https://staging.example.com/api/v1
```

Endpoints:

- `POST /athlete/auth/login`
- `POST /athlete/auth/logout`
- `GET /athlete/auth/user`
- `GET /athlete/dashboard`
- `POST /athlete/devices`
- `DELETE /athlete/devices`

## Firebase setup

Push notifications are disabled gracefully until configuration is added.

Android:

```text
android/app/google-services.json
```

iOS:

```text
ios/Runner/GoogleService-Info.plist
```

Add the iOS plist to the Runner target in Xcode. Upload the APNs authentication key to
Firebase. The development entitlement is currently set in `ios/Runner/Runner.entitlements`:

```xml
<key>aps-environment</key>
<string>development</string>
```

Change it to `production` for App Store/TestFlight builds.

Backend (website repository):

```env
FIREBASE_CREDENTIALS=/absolute/path/to/firebase-service-account.json
FIREBASE_PROJECT_ID=your-firebase-project-id
```

The Firebase service account must have permission to send FCM messages.

## Build

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build ios --debug --no-codesign
```

Release signing/App Store setup still needs to be configured for this separate app.

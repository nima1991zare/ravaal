# Ravaal mobile

Flutter Android local-first core for Persian task planning, habits, and a free
seven-day Jalali agenda. Data is stored in Drift and syncable local mutations
append an atomic outbox operation. Unimplemented server features are not exposed.

## Run

```shell
flutter pub get
dart run build_runner build
flutter run
```

Account and foreground sync routes are compiled into the visible app only when
an HTTPS API origin is provided:

```shell
flutter run --dart-define=RAVAAL_API_BASE_URL=https://api.example.ir \
  --dart-define=RAVAAL_APP_VERSION=0.1.0
```

Tokens and the installation identifier use Android Keystore-backed encrypted
storage. Builds without `RAVAAL_API_BASE_URL` do not expose account or sync UI.

Release builds require `android/key.properties` or the four `RAVAAL_KEY_*`
environment variables configured in `android/app/build.gradle.kts`.

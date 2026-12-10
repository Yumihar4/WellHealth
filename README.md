# WellHealth

WellHealth is an offline-first Android personal health journal. Today brings together active medication courses, appointments, blood pressure, weight and recovery notes. Records contains the individual journals. You contains profile visibility settings, helper access, PIN protection, PDF reports and encrypted backups.

## Run the combined test build

Use Flutter and an Android SDK with platform 37.0. From the repository root, run `flutter pub get`, `flutter analyze` and `flutter test`.

For offline use, run `flutter run`. To try sharing on an Android emulator with made-up accounts, start the Firebase Emulator Suite on the same PC:

~~~sh
firebase emulators:start --only auth,firestore --project demo-wellhealth --config firebase.test.json
flutter run --dart-define=WELLHEALTH_LOCAL_FIREBASE=true
~~~

The Android emulator reaches the PC through 10.0.2.2. The local sharing build uses a separate demo Firebase app and a loopback-only test server. Its accounts and cloud copies are temporary. For the helper walkthrough, use one virtual device per person. The owner enables sync, obtains the helper’s ID, selects sections and saves the grant. The helper enters the owner's ID to view those sections. The owner can revoke the grant.

Android release builds require your own signing configuration before distribution. Live Firebase sharing is a separate build option requiring owner-approved, deployed access rules and Email/Password authentication. For a live build, place the owner-provided google-services.json in android/app. The offline and demo builds use no production credentials.

## Using the tracker

- Enter medications exactly as prescribed. For a daily reminder, enter the desired local times. Courses with end dates queue up to 30 days at a time and refresh when the app opens. Android can delay notifications.
- Food estimates use manually entered grams and calories per 100 g from the source you provide. Planned meals are excluded from eaten totals.
- Emergency-card fields are opt-in. Calling opens the system dialer for confirmation.
- PDF export includes the selected category. Backup includes the profile and records, protected by the passphrase. Restore merges missing entries; review reminders after restoring.

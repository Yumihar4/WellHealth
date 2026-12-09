# WellHealth
WellHealth - Personal Health Management App

## Offline blood pressure tracker

The Android app stores readings in a private SQLite database on the device. Each reading has a measurement date and time, systolic pressure, and diastolic pressure in mmHg. Tap a reading to edit it. The trend chart plots the latest ten readings in measurement order.

With Flutter and the Android SDK installed, run these commands from the repository root:

~~~sh
flutter pub get
flutter test
flutter run
~~~

To create a debug APK, run `flutter build apk --debug`. Uninstalling the app removes its local readings.

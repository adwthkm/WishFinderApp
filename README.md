# WISH FINDER (Flutter)

Birthdays • Wishes • Friends • Gifts • Memories — cyan + pink theme.

## Run in VS Code
1. Unzip, open the `wish_finder` folder in VS Code (Flutter + Dart extensions installed).
2. In the terminal, run **once** to generate the android/ios/web/windows folders:
   `flutter create .`   (it does not overwrite `lib/` or `pubspec.yaml`)
3. `flutter pub get`
4. `flutter run`

## Demo login (demo data)
Username `adwaith` · DOB `14/3/2000` · Password `wish1234`
Or tap SIGN UP (new accounts get demo friends so the dashboard is populated).

## Firebase later
All data goes through `lib/store.dart` (`AppStore`). Set `kDemoMode = false` to remove
demo users, then swap each method for Firebase Auth / Firestore calls. Places marked `FIREBASE:` show where.

# DoTrack — Task Management App

A secure, modern productivity app built with Flutter and Firebase. DoTrack helps users create, organize, track, and complete daily tasks with deadlines, reminders, and progress tracking.

## Features

- Email/password and Google Sign-In authentication
- Cloud-synced tasks per user (Cloud Firestore)
- Create, edit, delete, complete tasks
- Due dates and times with local notifications
- Task categories and priorities
- Overdue detection, filtering, sorting, and search
- Progress tracking (completion percentage)
- Responsive layout (mobile + desktop)
- Light/dark-ready Material 3 theme
- Push notification test helper (Node.js)

## Technology Stack

- Flutter (Dart)
- Firebase Core, Auth, Cloud Firestore, Messaging
- Provider (state management)
- flutter_local_notifications, timezone, flutter_timezone
- shared_preferences
- google_sign_in

## Getting Started

1. Clone the repository
2. Run `flutter pub get`
3. Add Firebase config:
   - Place `google-services.json` under `android/app/`
   - Configure Firebase via FlutterFire CLI (`flutterfire configure`)
4. Run `flutter run`

## Security Notes

- No secrets are committed. Service-account JSON files are gitignored.
- Firestore rules restrict access to each user's own data.
- Firebase client config is public client identifiers; protect with security rules and API restrictions.

## Build Release

```bash
flutter build apk --release
flutter build appbundle --release
```

See RELEASE.md for Play Store release steps.


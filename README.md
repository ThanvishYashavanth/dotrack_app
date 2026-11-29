# DoTrack — Smart Task Management App

A modern, cross-platform task management application built with **Flutter and
Firebase**, designed to help users organize their daily activities, manage
deadlines, and stay productive through intelligent reminders and progress
tracking.

DoTrack combines a clean user experience with cloud-based data synchronization,
user authentication, and notification functionality to make everyday task
management simple and efficient.

## ✨ Key Features

### Authentication & User Management

- Email and password authentication
- Google Sign-In integration
- Firebase Authentication
- Google may automatically send users a notification when they first authorize
  DoTrack through Sign in with Google. This notification is sent and controlled
  by Google, not DoTrack.

### Task Management

- Create, edit, delete, and complete tasks
- Organize tasks by category and priority
- Set task deadlines with specific dates and times
- Search, filter, and sort tasks
- Automatically identify overdue tasks

### Notifications & Reminders

- Schedule local notifications for task deadlines
- Time-based task reminders
- Firebase Cloud Messaging integration
- Node.js notification sender utility for push notification testing

### Productivity & Progress Tracking

- Track completed and pending tasks
- View task completion percentage
- Monitor daily task progress
- Keep tasks synchronized through Cloud Firestore

### User Interface

- Material 3 design
- Light and dark theme readiness
- Responsive layouts for supported mobile and desktop platforms

## 🛠️ Technology Stack

- **Framework:** Flutter
- **Programming Language:** Dart
- **Backend:** Firebase
- **Authentication:** Firebase Authentication, Google Sign-In
- **Database:** Cloud Firestore
- **Push Notifications:** Firebase Cloud Messaging
- **Local Notifications:** flutter_local_notifications
- **State Management:** Provider
- **Local Storage:** shared_preferences
- **Timezone Handling:** timezone, flutter_timezone
- **Notification Utility:** Node.js

## 🏗️ Architecture & Implementation

DoTrack uses a structured Flutter application architecture with separate
responsibilities for:

- **Models** — task data representation
- **Providers** — application state management
- **Services** — authentication, task operations, and notifications
- **Screens** — authentication and task management interfaces
- **Widgets** — reusable UI components

Firebase provides authentication and cloud data services, while Provider manages
application state.

## 📸 Application Screenshots

![DoTrack sign-in screen](assets/screenshots/01-sign-in.png)

![DoTrack task dashboard](assets/screenshots/02-task-dashboard.png)

![DoTrack create task screen](assets/screenshots/03-create-task.png)

![DoTrack empty task dashboard](assets/screenshots/04-empty-dashboard.png)

## 🚀 Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio or Visual Studio Code
- Firebase project
- Git

### 1. Clone the Repository

```bash
git clone https://github.com/ThanvishYashavanth/dotrack_app.git
cd dotrack_app
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Configure Firebase

Connect the project to your own Firebase project.

- Configure Firebase Authentication.
- Enable the required sign-in providers.
- Set up Cloud Firestore.
- Configure Firebase Cloud Messaging.
- Add the required platform-specific Firebase configuration files.
- Use FlutterFire CLI to generate Firebase configuration when needed.

### 4. Run the Application

```bash
flutter run
```

## 📦 Build

Build an Android APK:

```bash
flutter build apk --release
```

Build an Android App Bundle:

```bash
flutter build appbundle --release
```

## 🔐 Security

- Firebase client configuration is used for application connectivity.
- Sensitive service-account credentials and signing files should remain outside
  version control.
- Service-account example files contain placeholders rather than private
  credentials.
- Firestore security rules should enforce authenticated, user-specific data
  access.
- Never commit private keys, passwords, access tokens, or production
  service-account credentials.

## 🎯 Project Objective

DoTrack was developed to explore and implement practical mobile application
development concepts, including:

- Cross-platform development with Flutter
- Firebase authentication and cloud integration
- State management using Provider
- Local and push notification workflows
- CRUD operations with Cloud Firestore
- Responsive user interface development
- Application configuration and release builds

## 👨‍💻 Developer

**DoTrack** is a Flutter-based productivity application developed as a project
demonstrating practical skills in mobile application development, backend
integration, and application architecture.

---

*Built with Flutter and Firebase.*

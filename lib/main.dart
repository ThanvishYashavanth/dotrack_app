import 'package:dotrack_app/app.dart';
import 'package:dotrack_app/firebase_options.dart';
import 'package:dotrack_app/services/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  // Prepare Flutter before initializing Firebase or notifications.
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Register the background Firebase Messaging handler.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  // Initialize Android and iOS local notifications,
  // notification permissions, time zones, and FCM listeners.
  await NotificationService.instance.initialize();

  // Start the application after initialization.
  runApp(const DoTrackApp());
}

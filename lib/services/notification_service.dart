import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:http/http.dart' as http;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../firebase_options.dart';
import '../models/task_model.dart';

/// Handles Firebase messages when the application is in the background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  if (kDebugMode) {
    debugPrint('Background FCM message received: ${message.messageId}');
  }
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'dotrack_updates',
    'DoTrack Notifications',
    description: 'Task updates and reminders from DoTrack.',
    importance: Importance.high,
  );

  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _registeredSubscription;
  StreamSubscription<String>? _unregisteredSubscription;
  StreamSubscription<User?>? _authSubscription;

  /// Current Firebase Installation ID.
  String? _installationId;

  /// UID whose Firestore record owns the installation ID.
  String? _installationUserId;

  /// Prevents outdated authentication events from overriding newer events.
  int _authChangeVersion = 0;

  /// Invalidates outdated reminder synchronization operations.
  int _reminderSyncVersion = 0;

  /// UID whose task reminders are currently being managed.
  String? _reminderUserId;

  /// Serializes reminder synchronization operations.
  Future<void> _reminderSyncQueue = Future<void>.value();

  bool _initialized = false;
  bool _localInitialized = false;

  /// Initializes local notifications and Firebase Messaging.
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    _initialized = true;

    try {
      // Subscribe before register(): registration events are not replayed.
      _registeredSubscription ??= _messaging.onRegistered.listen(
        (installationId) {
          _installationId = installationId;

          final user = _auth.currentUser;

          if (user != null) {
            unawaited(_saveInstallationIdForUser(user.uid, installationId));
          }
        },
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('FCM registration error: $error');
          }
        },
      );

      _unregisteredSubscription ??= _messaging.onUnregistered.listen(
        (installationId) {
          if (_installationId != installationId) {
            return;
          }

          _installationId = null;

          final previousUserId = _installationUserId;
          _installationUserId = null;

          if (previousUserId != null) {
            unawaited(_removeInstallationId(previousUserId, installationId));
          }
        },
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('FCM unregistration error: $error');
          }
        },
      );

      // Initialize timezone data.
      tz_data.initializeTimeZones();

      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));

      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );

      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _localNotifications.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          if (kDebugMode) {
            debugPrint('Notification tapped: ${response.payload}');
          }
        },
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      await androidPlugin?.createNotificationChannel(_channel);

      final localPermissionGranted = await androidPlugin
          ?.requestNotificationsPermission();

      if (kDebugMode) {
        debugPrint(
          'Android local notification permission granted: '
          '$localPermissionGranted',
        );
      }

      _localInitialized = true;

      // Request Firebase Messaging permissions.
      final permission = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (kDebugMode) {
        debugPrint(
          'Notification permission: ${permission.authorizationStatus}',
        );
      }

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Handle foreground FCM messages.
      _foregroundSubscription ??= FirebaseMessaging.onMessage.listen(
        (message) {
          unawaited(_handleForegroundMessage(message));
        },
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('Foreground message error: $error');
          }
        },
      );

      // Handle notification taps.
      _openedSubscription ??= FirebaseMessaging.onMessageOpenedApp.listen(
        (message) {
          if (kDebugMode) {
            debugPrint('Notification opened: ${message.data}');
          }
        },
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('Notification-open error: $error');
          }
        },
      );

      // Handle authentication changes.
      _authSubscription ??= _auth.authStateChanges().listen(
        (user) {
          unawaited(_handleAuthStateChanged(user));
        },
        onError: (Object error) {
          if (kDebugMode) {
            debugPrint('Auth-state listener error: $error');
          }
        },
      );

      final initialMessage = await _messaging.getInitialMessage();

      if (initialMessage != null && kDebugMode) {
        debugPrint('App launched from notification: ${initialMessage.data}');
      }

      if (kDebugMode) {
        debugPrint('DoTrack notification service initialized.');
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Notification initialization error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      _initialized = false;
    }
  }

  /// Handles Firebase authentication changes and installation ownership.
  Future<void> _handleAuthStateChanged(User? user) async {
    final changeVersion = ++_authChangeVersion;
    final newUserId = user?.uid;

    // Invalidate outstanding reminder synchronization immediately.
    ++_reminderSyncVersion;

    // Clean up reminders belonging to the previous account.
    final previousReminderUserId = _reminderUserId;

    if (previousReminderUserId != newUserId) {
      _reminderUserId = null;

      if (previousReminderUserId != null) {
        await _cancelTaskRemindersForUser(previousReminderUserId);
      }
    }

    if (changeVersion != _authChangeVersion ||
        _auth.currentUser?.uid != newUserId) {
      return;
    }

    // Remove the previous user's installation association.
    final previousUserId = _installationUserId;
    final installationId = _installationId;

    if (previousUserId != null && previousUserId != newUserId) {
      _installationUserId = null;

      if (installationId != null) {
        await _removeInstallationId(previousUserId, installationId);
      }
    }

    if (changeVersion != _authChangeVersion ||
        _auth.currentUser?.uid != newUserId) {
      return;
    }

    if (user == null) {
      return;
    }

    if (installationId != null) {
      await _saveInstallationIdForUser(user.uid, installationId);
    }

    if (changeVersion != _authChangeVersion ||
        _auth.currentUser?.uid != user.uid) {
      return;
    }

    await registerDeviceToken();
  }

  /// Cancels task reminders belonging to a specific user only.
  Future<void> _cancelTaskRemindersForUser(String userId) async {
    if (!_localInitialized) {
      return;
    }

    try {
      final pendingNotifications = await _localNotifications
          .pendingNotificationRequests();

      for (final notification in pendingNotifications) {
        final payload = notification.payload;

        if (payload == null || payload.isEmpty) {
          continue;
        }

        try {
          final decoded = jsonDecode(payload);

          if (decoded is! Map<String, dynamic>) {
            continue;
          }

          if (decoded['type'] != 'local_task_reminder' ||
              decoded['userId'] != userId) {
            continue;
          }

          await _localNotifications.cancel(id: notification.id);

          if (kDebugMode) {
            debugPrint(
              'Cancelled previous-user reminder: '
              'id=${notification.id}',
            );
          }
        } on FormatException {
          continue;
        }
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Reminder cleanup error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Synchronizes scheduled reminders with the signed-in user's tasks.
  ///
  /// Calls are serialized so overlapping task updates cannot interfere.
  Future<void> syncTaskReminders(List<Task> tasks) async {
    if (!_localInitialized) {
      if (kDebugMode) {
        debugPrint(
          'Cannot synchronize reminders: local notifications '
          'are not initialized.',
        );
      }
      return;
    }

    final user = _auth.currentUser;

    if (user == null) {
      if (kDebugMode) {
        debugPrint('Cannot synchronize reminders: no signed-in user.');
      }
      return;
    }

    final userId = user.uid;
    final syncVersion = ++_reminderSyncVersion;
    final taskSnapshot = List<Task>.unmodifiable(tasks);

    bool isCurrentSync() {
      return syncVersion == _reminderSyncVersion &&
          _auth.currentUser?.uid == userId;
    }

    // Queue this operation behind any previous synchronization.
    final previousSync = _reminderSyncQueue;
    final completer = Completer<void>();

    _reminderSyncQueue = completer.future;

    try {
      await previousSync;

      if (!isCurrentSync()) {
        return;
      }

      await _performReminderSync(
        tasks: taskSnapshot,
        userId: userId,
        isCurrentSync: isCurrentSync,
      );
    } finally {
      completer.complete();
    }
  }

  /// Performs the actual reminder synchronization.
  Future<void> _performReminderSync({
    required List<Task> tasks,
    required String userId,
    required bool Function() isCurrentSync,
  }) async {
    try {
      // Remove reminders belonging to a previous account.
      final previousUserId = _reminderUserId;

      if (previousUserId != null && previousUserId != userId) {
        await _cancelTaskRemindersForUser(previousUserId);

        if (!isCurrentSync()) {
          return;
        }
      }

      _reminderUserId = userId;

      final now = DateTime.now();
      final eligibleTaskIds = <String>{};

      // Identify incomplete tasks with future due dates.
      for (final task in tasks) {
        final dueAt = task.dueAt;

        if (task.completed || dueAt == null || !dueAt.isAfter(now)) {
          continue;
        }

        eligibleTaskIds.add(task.id);
      }

      final existingNotifications = await _localNotifications
          .pendingNotificationRequests();

      if (!isCurrentSync()) {
        return;
      }

      // Cancel obsolete reminders belonging to this user only.
      for (final notification in existingNotifications) {
        if (!isCurrentSync()) {
          return;
        }

        final payload = notification.payload;

        if (payload == null || payload.isEmpty) {
          continue;
        }

        try {
          final decoded = jsonDecode(payload);

          if (decoded is! Map<String, dynamic>) {
            continue;
          }

          if (decoded['type'] != 'local_task_reminder' ||
              decoded['userId'] != userId) {
            continue;
          }

          final taskId = decoded['taskId'];

          if (taskId is! String || !eligibleTaskIds.contains(taskId)) {
            await _localNotifications.cancel(id: notification.id);

            if (!isCurrentSync()) {
              return;
            }

            if (kDebugMode) {
              debugPrint(
                'Cancelled obsolete reminder: '
                'id=${notification.id}, taskId=$taskId',
              );
            }
          }
        } on FormatException {
          continue;
        }
      }

      var scheduledCount = 0;

      // Schedule each eligible task separately.
      for (final task in tasks) {
        if (!isCurrentSync()) {
          return;
        }

        final dueAt = task.dueAt;

        if (task.completed || dueAt == null || !dueAt.isAfter(DateTime.now())) {
          continue;
        }

        final notificationId = _notificationIdFor(userId, task.id);

        final scheduledDate = tz.TZDateTime.from(dueAt, tz.local);

        try {
          await _localNotifications.zonedSchedule(
            id: notificationId,
            title: 'DoTrack task reminder',
            body: task.title.isEmpty
                ? 'One of your tasks is due.'
                : 'Task due: ${task.title}',
            scheduledDate: scheduledDate,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                _channel.id,
                _channel.name,
                channelDescription: _channel.description,
                importance: Importance.high,
                priority: Priority.high,
              ),
              iOS: const DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: jsonEncode({
              'type': 'local_task_reminder',
              'userId': userId,
              'taskId': task.id,
            }),
          );

          // Do not leave a reminder behind if authentication changed
          // while the scheduling operation was running.
          if (!isCurrentSync()) {
            await _localNotifications.cancel(id: notificationId);
            return;
          }

          scheduledCount++;

          if (kDebugMode) {
            debugPrint(
              'Scheduled task reminder: '
              'id=$notificationId, '
              'taskId=${task.id}, '
              'dueAt=$dueAt, '
              'scheduledAt=$scheduledDate',
            );
          }
        } catch (error, stackTrace) {
          if (kDebugMode) {
            debugPrint(
              'Failed to schedule reminder for task '
              '${task.id}: $error',
            );
            debugPrintStack(stackTrace: stackTrace);
          }
        }
      }

      if (!isCurrentSync()) {
        return;
      }

      if (kDebugMode) {
        debugPrint('Task reminders synchronized: ${eligibleTaskIds.length}');

        debugPrint('Task reminders scheduled successfully: $scheduledCount');

        final pendingNotifications = await _localNotifications
            .pendingNotificationRequests();

        if (!isCurrentSync()) {
          return;
        }

        debugPrint(
          'DoTrack pending local notifications: '
          '${pendingNotifications.length}',
        );

        for (final notification in pendingNotifications) {
          debugPrint(
            'Pending notification: '
            'id=${notification.id}, '
            'title=${notification.title}, '
            'payload=${notification.payload}',
          );
        }
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Task reminder synchronization error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Generates a repeatable notification ID for a user and task.
  int _notificationIdFor(String userId, String taskId) {
    final value = '$userId:$taskId';
    var hash = 2166136261;

    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }

    return hash == 0 ? 1 : hash;
  }

  /// Requests FCM registration for this app installation.
  ///
  /// Firebase Installation ID is delivered through onRegistered.
  Future<void> registerDeviceToken() async {
    final user = _auth.currentUser;

    if (user == null) {
      if (kDebugMode) {
        debugPrint('Cannot register FCM installation: user is not signed in.');
      }
      return;
    }

    try {
      await _messaging.register();

      if (kDebugMode) {
        debugPrint('FCM installation registration requested.');
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Unable to register FCM installation: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Saves the Firebase Installation ID under the specified user.
  Future<void> _saveInstallationIdForUser(
    String userId,
    String installationId,
  ) async {
    if (installationId.isEmpty || _auth.currentUser?.uid != userId) {
      return;
    }

    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('fcmInstallations')
          .doc(installationId)
          .set({
            'installationId': installationId,
            'platform': defaultTargetPlatform.name,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      if (_auth.currentUser?.uid != userId) {
        await _removeInstallationId(userId, installationId);
        return;
      }

      _installationUserId = userId;

      if (kDebugMode) {
        debugPrint('FCM installation ID saved successfully.');
      }
    } on FirebaseException catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          'Unable to save FCM installation ID: '
          '${error.code} - ${error.message}',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Unexpected FCM installation save error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Removes an installation ID from a specific user's records.
  Future<void> _removeInstallationId(
    String userId,
    String installationId,
  ) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('fcmInstallations')
          .doc(installationId)
          .delete();

      if (kDebugMode) {
        debugPrint('FCM installation removed from Firestore.');
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Unable to remove FCM installation: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Displays FCM notifications while the app is in the foreground.
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    try {
      await _showForegroundNotification(message);
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Foreground notification error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;

    final title = notification?.title ?? message.data['title']?.toString();

    final body = notification?.body ?? message.data['body']?.toString();

    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      if (kDebugMode) {
        debugPrint('FCM message has no title or body.');
      }
      return;
    }

    await _localNotifications.show(
      id: message.hashCode & 0x7fffffff,
      title: title ?? 'DoTrack',
      body: body ?? 'You have a task update.',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: jsonEncode(message.data),
    );
  }

  /// Requests a test notification from an authenticated HTTPS backend.
  Future<Map<String, dynamic>> sendTestNotification({
    required String backendUrl,
    String title = 'DoTrack Test',
    String body = 'Push notifications are working!',
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in to DoTrack first.');
    }

    final uri = Uri.tryParse(backendUrl);

    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw ArgumentError('A valid HTTPS backend URL is required.');
    }

    final idToken = await user.getIdToken();

    if (idToken == null || idToken.isEmpty) {
      throw StateError('Unable to obtain a Firebase ID token.');
    }

    if (_auth.currentUser?.uid != user.uid) {
      throw StateError(
        'Your signed-in account changed. '
        'Please try the request again.',
      );
    }

    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode({'title': title, 'body': body}),
        )
        .timeout(const Duration(seconds: 20));

    dynamic decoded;

    try {
      decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
    } on FormatException {
      throw FormatException(
        'Invalid backend response (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? message;

      if (decoded is Map) {
        message = decoded['message']?.toString();
        message ??= decoded['error']?.toString();
      }

      var errorText =
          'Notification request failed: HTTP ${response.statusCode}';

      if (message != null) {
        errorText = '$errorText - $message';
      }

      throw Exception(errorText);
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected backend response format.');
    }

    return decoded;
  }

  /// Unregisters this app installation from Firebase Cloud Messaging.
  ///
  /// Kept as deleteToken for compatibility with existing call sites.
  Future<void> deleteToken() async {
    final installationId = _installationId;
    final ownerUserId = _installationUserId ?? _auth.currentUser?.uid;

    try {
      await _messaging.unregister();

      if (ownerUserId != null && installationId != null) {
        await _removeInstallationId(ownerUserId, installationId);
      }

      _installationId = null;
      _installationUserId = null;

      if (kDebugMode) {
        debugPrint('FCM installation unregistered successfully.');
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Unable to unregister FCM installation: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  /// Cancels service listeners when the service is no longer needed.
  Future<void> dispose() async {
    // Invalidate outstanding asynchronous operations.
    _authChangeVersion++;
    _reminderSyncVersion++;

    _reminderUserId = null;

    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _registeredSubscription?.cancel();
    await _unregisteredSubscription?.cancel();
    await _authSubscription?.cancel();

    _foregroundSubscription = null;
    _openedSubscription = null;
    _registeredSubscription = null;
    _unregisteredSubscription = null;
    _authSubscription = null;

    _installationId = null;
    _installationUserId = null;

    _initialized = false;
    _localInitialized = false;
  }
}

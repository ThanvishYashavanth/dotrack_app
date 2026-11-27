import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dotrack_app/models/task_model.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TaskService {
  TaskService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String? get _userId => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>> _tasksReference(String userId) {
    return _firestore.collection('users').doc(userId).collection('tasks');
  }

  /// Stream of the signed-in user's tasks, newest first.
  Stream<List<Task>> getTasks() {
    final userId = _userId;

    if (userId == null) {
      return Stream.value(const <Task>[]);
    }

    return _tasksReference(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(Task.fromFirestore).toList());
  }

  Future<void> addTask({
    required String title,
    String description = '',
    DateTime? dueAt,
    String? category,
    int priority = 0,
  }) async {
    final userId = _userId;

    if (userId == null) {
      throw StateError('User is not logged in.');
    }

    await _tasksReference(userId).add({
      'title': title.trim(),
      'description': description.trim(),
      'completed': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'dueAt': dueAt == null ? null : Timestamp.fromDate(dueAt),
      'reminderSent': false,
      'category': TaskCategories.normalize(category),
      'priority': priority.clamp(0, 3),
    });
  }

  Future<void> updateTask({
    required String taskId,
    required String title,
    required String description,
    DateTime? dueAt,
    String? category,
    int? priority,
  }) async {
    final userId = _userId;

    if (userId == null) {
      throw StateError('User is not logged in.');
    }

    final taskReference = _tasksReference(userId).doc(taskId);
    final existingTask = await taskReference.get();

    if (!existingTask.exists) {
      throw StateError('Task not found.');
    }

    final oldDueAt = _readDate(existingTask.data()?['dueAt']);
    final deadlineChanged = oldDueAt != dueAt;

    await taskReference.update({
      'title': title.trim(),
      'description': description.trim(),
      'dueAt': dueAt == null ? null : Timestamp.fromDate(dueAt),
      'updatedAt': FieldValue.serverTimestamp(),
      if (deadlineChanged) 'reminderSent': false,
      if (category != null) 'category': TaskCategories.normalize(category),
      if (priority != null) 'priority': priority.clamp(0, 3),
    });
  }

  Future<void> toggleTask({
    required String taskId,
    required bool completed,
  }) async {
    final userId = _userId;

    if (userId == null) {
      throw StateError('User is not logged in.');
    }

    await _tasksReference(userId).doc(taskId).update({
      'completed': completed,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteTask(String taskId) async {
    final userId = _userId;

    if (userId == null) {
      throw StateError('User is not logged in.');
    }

    await _tasksReference(userId).doc(taskId).delete();
  }

  DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

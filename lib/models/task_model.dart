import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a single task owned by a user.
///
/// Fields are nullable-by-default so existing Firestore documents that lack
/// newer fields (category/priority) still parse without errors.
class Task {
  final String id;
  final String title;
  final String description;
  final bool completed;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? dueAt;
  final bool reminderSent;
  final String? category;
  final int priority;

  const Task({
    required this.id,
    required this.title,
    this.description = '',
    this.completed = false,
    this.createdAt,
    this.updatedAt,
    this.dueAt,
    this.reminderSent = false,
    this.category,
    this.priority = 0,
  });

  Task copyWith({
    String? id,
    String? title,
    String? description,
    bool? completed,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? dueAt,
    bool? reminderSent,
    String? category,
    int? priority,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      completed: completed ?? this.completed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      dueAt: dueAt ?? this.dueAt,
      reminderSent: reminderSent ?? this.reminderSent,
      category: category ?? this.category,
      priority: priority ?? this.priority,
    );
  }

  /// Whether the task's due date has already passed and it is still open.
  bool get isOverdue {
    final due = dueAt;
    return due != null && !completed && due.isBefore(DateTime.now());
  }

  factory Task.fromFirestore(DocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data() ?? {};

    return Task(
      id: document.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      completed: data['completed'] as bool? ?? false,
      createdAt: _readDate(data['createdAt']),
      updatedAt: _readDate(data['updatedAt']),
      dueAt: _readDate(data['dueAt']),
      reminderSent: data['reminderSent'] as bool? ?? false,
      category: data['category'] as String?,
      priority: (data['priority'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'completed': completed,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': updatedAt != null
          ? Timestamp.fromDate(updatedAt!)
          : FieldValue.serverTimestamp(),
      'dueAt': dueAt != null ? Timestamp.fromDate(dueAt!) : null,
      'reminderSent': reminderSent,
      'category': category,
      'priority': priority,
    };
  }

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }
}

/// Predefined task categories used by the filter UI.
abstract class TaskCategories {
  TaskCategories._();

  static const List<String> all = <String>[
    'Personal',
    'Work',
    'Shopping',
    'Health',
    'Learning',
    'Other',
  ];

  static const String defaultCategory = 'Other';

  static String normalize(String? category) {
    if (category == null || category.trim().isEmpty) {
      return defaultCategory;
    }

    final trimmed = category.trim();

    for (final String candidate in all) {
      if (candidate.toLowerCase() == trimmed.toLowerCase()) {
        return candidate;
      }
    }

    return trimmed;
  }
}

/// Predefined priority levels for tasks.
abstract class TaskPriority {
  TaskPriority._();

  static const List<int> levels = <int>[0, 1, 2, 3];

  static const Map<int, String> labels = <int, String>{
    0: 'None',
    1: 'Low',
    2: 'Medium',
    3: 'High',
  };

  static String labelOf(int priority) => labels[priority.clamp(0, 3)] ?? 'None';
}

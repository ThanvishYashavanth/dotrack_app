import 'dart:async';

import 'package:dotrack_app/models/task_model.dart';
import 'package:dotrack_app/services/notification_service.dart';
import 'package:dotrack_app/services/task_service.dart';
import 'package:flutter/foundation.dart';

enum TaskFilter { all, active, completed, overdue }

enum TaskSort { newest, dueDate, priority, title }

class TaskProvider extends ChangeNotifier {
  TaskProvider({TaskService? taskService})
    : _taskService = taskService ?? TaskService() {
    _listenToTasks();
  }

  final TaskService _taskService;

  List<Task> _tasks = [];

  bool _loading = true;
  bool _actionLoading = false;
  bool _refreshing = false;
  bool _disposed = false;

  String? _errorMessage;

  TaskFilter _filter = TaskFilter.all;
  TaskSort _sort = TaskSort.newest;

  String? _searchQuery;
  String? _selectedCategory;

  StreamSubscription<List<Task>>? _tasksSubscription;

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------

  List<Task> get tasks => _filteredAndSortedTasks();

  List<Task> get allTasks => List.unmodifiable(_tasks);

  bool get loading => _loading;

  bool get actionLoading => _actionLoading;

  String? get errorMessage => _errorMessage;

  int get totalTasks => _tasks.length;

  int get completedTasks => _tasks.where((task) => task.completed).length;

  int get pendingTasks => _tasks.where((task) => !task.completed).length;

  int get overdueTasks => _tasks.where((task) => task.isOverdue).length;

  double get completionPercentage =>
      _tasks.isEmpty ? 0 : completedTasks / totalTasks;

  TaskFilter get currentFilter => _filter;

  TaskSort get currentSort => _sort;

  String? get searchQuery => _searchQuery;

  String? get selectedCategory => _selectedCategory;

  List<String> get categories {
    final categorySet = <String>{};

    for (final task in _tasks) {
      categorySet.add(TaskCategories.normalize(task.category));
    }

    final result = categorySet.toList()..sort();

    return List.unmodifiable(result);
  }

  // ---------------------------------------------------------------------------
  // Filtering and sorting
  // ---------------------------------------------------------------------------

  List<Task> _filteredAndSortedTasks() {
    Iterable<Task> result = _tasks;

    switch (_filter) {
      case TaskFilter.active:
        result = result.where((task) => !task.completed);
        break;

      case TaskFilter.completed:
        result = result.where((task) => task.completed);
        break;

      case TaskFilter.overdue:
        result = result.where((task) => task.isOverdue);
        break;

      case TaskFilter.all:
        break;
    }

    final category = _selectedCategory;

    if (category != null && category.isNotEmpty) {
      result = result.where(
        (task) => TaskCategories.normalize(task.category) == category,
      );
    }

    final query = _searchQuery;

    if (query != null && query.trim().isNotEmpty) {
      final lowerQuery = query.trim().toLowerCase();

      result = result.where(
        (task) =>
            task.title.toLowerCase().contains(lowerQuery) ||
            task.description.toLowerCase().contains(lowerQuery),
      );
    }

    final list = result.toList();

    switch (_sort) {
      case TaskSort.newest:
        list.sort((a, b) {
          final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

          return bDate.compareTo(aDate);
        });
        break;

      case TaskSort.dueDate:
        list.sort((a, b) {
          final aDate = a.dueAt ?? DateTime(2100);
          final bDate = b.dueAt ?? DateTime(2100);

          return aDate.compareTo(bDate);
        });
        break;

      case TaskSort.priority:
        list.sort((a, b) => b.priority.compareTo(a.priority));
        break;

      case TaskSort.title:
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
    }

    return List.unmodifiable(list);
  }

  // ---------------------------------------------------------------------------
  // Filter controls
  // ---------------------------------------------------------------------------

  void setFilter(TaskFilter filter) {
    if (_disposed || _filter == filter) return;

    _filter = filter;
    notifyListeners();
  }

  void setSort(TaskSort sort) {
    if (_disposed || _sort == sort) return;

    _sort = sort;
    notifyListeners();
  }

  void setSearchQuery(String? query) {
    if (_disposed || _searchQuery == query) return;

    _searchQuery = query;
    notifyListeners();
  }

  void setCategory(String? category) {
    if (_disposed || _selectedCategory == category) return;

    _selectedCategory = category;
    notifyListeners();
  }

  void clearFilters() {
    if (_disposed) return;

    _filter = TaskFilter.all;
    _sort = TaskSort.newest;
    _searchQuery = null;
    _selectedCategory = null;

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Task stream
  // ---------------------------------------------------------------------------

  void _listenToTasks() {
    if (_disposed) return;

    _loading = true;
    _errorMessage = null;

    notifyListeners();

    try {
      _tasksSubscription = _taskService.getTasks().listen(
        (tasks) {
          if (_disposed) return;

          _tasks = List.unmodifiable(tasks);
          _loading = false;
          _errorMessage = null;

          _syncTaskReminders(_tasks);

          notifyListeners();
        },
        onError: (Object error, StackTrace stackTrace) {
          if (_disposed) return;

          debugPrint('TASK STREAM ERROR: $error');
          debugPrintStack(stackTrace: stackTrace);

          _loading = false;
          _errorMessage = 'Unable to load your tasks. Please try again.';

          notifyListeners();
        },
      );
    } catch (error, stackTrace) {
      if (_disposed) return;

      debugPrint('TASK LISTENER ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      _loading = false;
      _errorMessage = 'Unable to load your tasks. Please try again.';

      notifyListeners();
    }
  }

  Future<void> _syncTaskReminders(List<Task> tasks) async {
    try {
      await NotificationService.instance.syncTaskReminders(tasks);
    } catch (error, stackTrace) {
      debugPrint('TASK REMINDER SYNC ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> refreshTasks() async {
    if (_disposed || _refreshing) return;

    _refreshing = true;

    try {
      final previousSubscription = _tasksSubscription;
      _tasksSubscription = null;

      await previousSubscription?.cancel();

      if (!_disposed) {
        _listenToTasks();
      }
    } catch (error, stackTrace) {
      if (_disposed) return;

      debugPrint('REFRESH TASKS ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      _loading = false;
      _errorMessage = 'Unable to refresh your tasks. Please try again.';

      notifyListeners();
    } finally {
      _refreshing = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Add task
  // ---------------------------------------------------------------------------

  Future<bool> addTask({
    required String title,
    String description = '',
    DateTime? dueAt,
    String? category,
    int priority = 0,
  }) async {
    if (_actionLoading || _disposed) return false;

    _setActionLoading(true);
    _clearError();

    try {
      await _taskService.addTask(
        title: title,
        description: description,
        dueAt: dueAt,
        category: category,
        priority: priority,
      );

      return true;
    } catch (error, stackTrace) {
      _handleActionError(
        'ADD TASK ERROR',
        'Unable to add task. Please try again.',
        error,
        stackTrace,
      );

      return false;
    } finally {
      _setActionLoading(false);
    }
  }

  // ---------------------------------------------------------------------------
  // Update task
  // ---------------------------------------------------------------------------

  Future<bool> updateTask({
    required String taskId,
    required String title,
    String description = '',
    DateTime? dueAt,
    String? category,
    int? priority,
  }) async {
    if (_actionLoading || _disposed) return false;

    _setActionLoading(true);
    _clearError();

    try {
      await _taskService.updateTask(
        taskId: taskId,
        title: title,
        description: description,
        dueAt: dueAt,
        category: category,
        priority: priority,
      );

      return true;
    } catch (error, stackTrace) {
      _handleActionError(
        'UPDATE TASK ERROR',
        'Unable to update task. Please try again.',
        error,
        stackTrace,
      );

      return false;
    } finally {
      _setActionLoading(false);
    }
  }

  // ---------------------------------------------------------------------------
  // Toggle task
  // ---------------------------------------------------------------------------

  Future<bool> toggleTask({
    required String taskId,
    required bool completed,
  }) async {
    if (_actionLoading || _disposed) return false;

    _setActionLoading(true);
    _clearError();

    try {
      await _taskService.toggleTask(taskId: taskId, completed: completed);

      return true;
    } catch (error, stackTrace) {
      _handleActionError(
        'TOGGLE TASK ERROR',
        'Unable to update task. Please try again.',
        error,
        stackTrace,
      );

      return false;
    } finally {
      _setActionLoading(false);
    }
  }

  // ---------------------------------------------------------------------------
  // Delete task
  // ---------------------------------------------------------------------------

  Future<bool> deleteTask(String taskId) async {
    if (_actionLoading || _disposed) return false;

    _setActionLoading(true);
    _clearError();

    try {
      await _taskService.deleteTask(taskId);

      return true;
    } catch (error, stackTrace) {
      _handleActionError(
        'DELETE TASK ERROR',
        'Unable to delete task. Please try again.',
        error,
        stackTrace,
      );

      return false;
    } finally {
      _setActionLoading(false);
    }
  }

  // ---------------------------------------------------------------------------
  // Error handling
  // ---------------------------------------------------------------------------

  void clearError() {
    if (_disposed || _errorMessage == null) return;

    _clearError();
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  void _handleActionError(
    String label,
    String message,
    Object error,
    StackTrace stackTrace,
  ) {
    debugPrint('$label: $error');
    debugPrintStack(stackTrace: stackTrace);

    if (_disposed) return;

    _errorMessage = message;
    notifyListeners();
  }

  void _setActionLoading(bool value) {
    if (_disposed || _actionLoading == value) return;

    _actionLoading = value;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Dispose
  // ---------------------------------------------------------------------------

  @override
  void dispose() {
    if (_disposed) return;

    _disposed = true;

    final subscription = _tasksSubscription;
    _tasksSubscription = null;

    if (subscription != null) {
      unawaited(subscription.cancel());
    }

    super.dispose();
  }
}

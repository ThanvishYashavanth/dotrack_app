import 'package:dotrack_app/models/task_model.dart';
import 'package:dotrack_app/providers/task_provider.dart';
import 'package:dotrack_app/widgets/task_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class TaskTile extends StatelessWidget {
  final Task task;

  const TaskTile({super.key, required this.task});

  Future<void> _editTask(BuildContext context) async {
    final TaskProvider taskProvider = context.read<TaskProvider>();

    await showDialog<void>(
      context: context,
      builder: (_) {
        return TaskDialog(task: task, taskProvider: taskProvider);
      },
    );
  }

  Future<void> _toggleTask(BuildContext context, bool completed) async {
    final TaskProvider taskProvider = context.read<TaskProvider>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final bool success = await taskProvider.toggleTask(
      taskId: task.id,
      completed: completed,
    );

    if (!success) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(taskProvider.errorMessage ?? 'Unable to update task.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _deleteTask(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Task'),
          content: Text('Are you sure you want to delete "${task.title}"?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    final TaskProvider taskProvider = context.read<TaskProvider>();

    final bool success = await taskProvider.deleteTask(task.id);

    if (!context.mounted) {
      return;
    }

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(taskProvider.errorMessage ?? 'Unable to delete task.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _chip(String label, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = Theme.of(context).colorScheme.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _editTask(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: task.completed,
                onChanged: (bool? value) {
                  if (value == null) {
                    return;
                  }

                  _toggleTask(context, value);
                },
                activeColor: primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: task.completed
                            ? Colors.grey.shade500
                            : const Color(0xFF111827),
                        decoration: task.completed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (task.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        task.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: task.completed
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                    ],
                    if (task.category != null ||
                        task.priority > 0 ||
                        task.isOverdue) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (task.isOverdue)
                            _chip(
                              'Overdue',
                              const Color(0xFFDC2626),
                              const Color(0xFFFEE2E2),
                            ),
                          if (task.category != null &&
                              task.category!.trim().isNotEmpty)
                            _chip(
                              task.category!,
                              const Color(0xFF4F46E5),
                              const Color(0xFFEEF2FF),
                            ),
                          if (task.priority > 0)
                            _chip(
                              TaskPriority.labelOf(task.priority),
                              const Color(0xFFF59E0B),
                              const Color(0xFFFEF3C7),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          task.completed
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 16,
                          color: task.completed
                              ? Colors.green
                              : Colors.grey.shade500,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          task.completed ? 'Completed' : 'Pending',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: task.completed
                                ? Colors.green.shade700
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Task options',
                onSelected: (String value) {
                  if (value == 'edit') {
                    _editTask(context);
                  }

                  if (value == 'delete') {
                    _deleteTask(context);
                  }
                },
                itemBuilder: (BuildContext context) {
                  return const [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_rounded),
                          SizedBox(width: 10),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, color: Colors.red),
                          SizedBox(width: 10),
                          Text('Delete'),
                        ],
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

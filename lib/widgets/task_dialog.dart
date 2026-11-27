import 'package:dotrack_app/models/task_model.dart';
import 'package:dotrack_app/providers/task_provider.dart';
import 'package:flutter/material.dart';

class TaskDialog extends StatefulWidget {
  final Task? task;
  final TaskProvider taskProvider;

  const TaskDialog({super.key, this.task, required this.taskProvider});

  bool get isEditing => task != null;

  @override
  State<TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<TaskDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  DateTime? _dueAt;
  bool _saving = false;
  String _category = TaskCategories.defaultCategory;
  int _priority = 0;

  static const Color _primary = Color(0xFF4F46E5);

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(text: widget.task?.title ?? '');

    _descriptionController = TextEditingController(
      text: widget.task?.description ?? '',
    );

    _dueAt = widget.task?.dueAt;
    _category = TaskCategories.normalize(widget.task?.category);
    _priority = (widget.task?.priority ?? 0).clamp(0, 3);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Future<void> _selectDueDate() async {
    final now = DateTime.now();

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(2100),
      helpText: 'Select task due date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _primary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF111827),
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedDate == null || !mounted) return;

    setState(() {
      final existingTime = _dueAt;

      _dueAt = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        existingTime?.hour ?? 9,
        existingTime?.minute ?? 0,
      );
    });
  }

  Future<void> _selectDueTime() async {
    final now = DateTime.now();

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: _dueAt != null
          ? TimeOfDay.fromDateTime(_dueAt!)
          : TimeOfDay.fromDateTime(now),
      helpText: 'Select task due time',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _primary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF111827),
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedTime == null || !mounted) return;

    setState(() {
      final baseDate = _dueAt ?? DateTime.now();

      _dueAt = DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );
    });
  }

  void _clearDueDate() {
    setState(() {
      _dueAt = null;
    });
  }

  Future<void> _saveTask() async {
    FocusScope.of(context).unfocus();

    if (_saving || widget.taskProvider.actionLoading) return;

    if (!_formKey.currentState!.validate()) return;

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    if (_dueAt != null && _dueAt!.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please select a future due date and time.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    setState(() {
      _saving = true;
    });

    bool success = false;

    try {
      if (widget.isEditing) {
        success = await widget.taskProvider.updateTask(
          taskId: widget.task!.id,
          title: title,
          description: description,
          dueAt: _dueAt,
          category: _category,
          priority: _priority,
        );
      } else {
        success = await widget.taskProvider.addTask(
          title: title,
          description: description,
          dueAt: _dueAt,
          category: _category,
          priority: _priority,
        );
      }
    } catch (error) {
      debugPrint('SAVE TASK ERROR: $error');
    }

    if (!mounted) return;

    setState(() {
      _saving = false;
    });

    if (success) {
      Navigator.of(context).pop();
      return;
    }

    final message =
        widget.taskProvider.errorMessage ??
        'Unable to save your task. Please try again.';

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);

    final width = screen.width > 760 ? 700.0 : screen.width - 28;

    final height = screen.height > 700
        ? screen.height * 0.88
        : screen.height - 24;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      child: Container(
        width: width,
        constraints: BoxConstraints(maxHeight: height),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 40,
              offset: const Offset(0, 20),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    screen.width < 500 ? 20 : 30,
                    24,
                    screen.width < 500 ? 20 : 30,
                    20,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('Task title', required: true),
                        const SizedBox(height: 9),
                        TextFormField(
                          controller: _titleController,
                          autofocus: !widget.isEditing,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _inputDecoration(
                            hint: 'What do you need to do?',
                            icon: Icons.title_rounded,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter a task title.';
                            }

                            if (value.trim().length < 2) {
                              return 'Task title is too short.';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                        _buildFieldLabel('Description', required: false),
                        const SizedBox(height: 9),
                        TextFormField(
                          controller: _descriptionController,
                          textCapitalization: TextCapitalization.sentences,
                          keyboardType: TextInputType.multiline,
                          minLines: 5,
                          maxLines: 10,
                          decoration: _inputDecoration(
                            hint: 'Add some details about this task...',
                            icon: Icons.notes_rounded,
                            multiline: true,
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildFieldLabel('Category', required: false),
                        const SizedBox(height: 9),
                        DropdownButtonFormField<String>(
                          initialValue: _category,
                          decoration: _inputDecoration(
                            hint: 'Select category',
                            icon: Icons.category_rounded,
                          ),
                          items: TaskCategories.all
                              .map(
                                (c) => DropdownMenuItem<String>(
                                  value: c,
                                  child: Text(c),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _category = v);
                          },
                        ),
                        const SizedBox(height: 24),
                        _buildFieldLabel('Priority', required: false),
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 8,
                          children: List.generate(4, (i) {
                            final selected = _priority == i;
                            return ChoiceChip(
                              label: Text(TaskPriority.labelOf(i)),
                              selected: selected,
                              onSelected: (_) => setState(() => _priority = i),
                              selectedColor: _primary,
                              labelStyle: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFF374151),
                                fontWeight: FontWeight.w700,
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 24),
                        _buildFieldLabel('Due date and time', required: false),
                        const SizedBox(height: 9),
                        _buildDueDateCard(),
                        const SizedBox(height: 24),
                        _buildTipCard(),
                      ],
                    ),
                  ),
                ),
              ),
              _buildBottomButtons(),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    bool multiline = false,
  }) {
    return InputDecoration(
      hintText: hint,
      alignLabelWithHint: multiline,
      prefixIcon: multiline
          ? Padding(
              padding: const EdgeInsets.only(bottom: 90),
              child: Icon(icon),
            )
          : Icon(icon),
      filled: true,
      fillColor: const Color(0xFFF8F9FC),
      contentPadding: const EdgeInsets.all(18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _primary, width: 2),
      ),
    );
  }

  Widget _buildDueDateCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_dueAt == null)
            const Row(
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  color: _primary,
                  size: 22,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No deadline set',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                const Icon(
                  Icons.event_available_rounded,
                  color: _primary,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatDate(_dueAt!),
                        style: const TextStyle(
                          color: Color(0xFF111827),
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatTime(_dueAt!),
                        style: const TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _clearDueDate,
                  tooltip: 'Remove deadline',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _selectDueDate,
                  icon: const Icon(Icons.calendar_month_rounded, size: 19),
                  label: const Text('Choose date'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _selectDueTime,
                  icon: const Icon(Icons.access_time_rounded, size: 19),
                  label: const Text('Choose time'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'A deadline is optional. You can add or change it anytime.',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(26, 24, 18, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4F46E5), Color(0xFF6366F1)],
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Icon(
              widget.isEditing
                  ? Icons.edit_note_rounded
                  : Icons.add_task_rounded,
              color: Colors.white,
              size: 29,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isEditing ? 'Edit task' : 'Create a task',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.isEditing
                      ? 'Update your task details'
                      : 'Add something you want to accomplish',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label, {required bool required}) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Color(0xFF374151),
          ),
        ),
        if (required)
          const Text(
            ' *',
            style: TextStyle(
              color: Color(0xFFDC2626),
              fontWeight: FontWeight.w800,
            ),
          ),
      ],
    );
  }

  Widget _buildTipCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(17),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded, color: _primary),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Tip: Set a due date and time if you want a deadline for your task. Automatic reminders will require the server notification setup as well.',
              style: TextStyle(
                color: Color(0xFF4338CA),
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomButtons() {
    final busy = _saving || widget.taskProvider.actionLoading;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                side: const BorderSide(color: Color(0xFFD1D5DB)),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: busy ? null : _saveTask,
              icon: busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      widget.isEditing ? Icons.save_rounded : Icons.add_rounded,
                    ),
              label: Text(
                busy
                    ? 'Saving...'
                    : widget.isEditing
                    ? 'Save Changes'
                    : 'Create Task',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

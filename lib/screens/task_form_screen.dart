import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../widgets/lifecycle_observer_mixin.dart';
import 'validators.dart';

/// Values typed into the form.
class TaskDraft {
  const TaskDraft(this.title, this.description, this.priority, this.dueDate);
  final String title;
  final String description;
  final int priority;
  final String? dueDate;
}

/// Bottom sheet used for both adding and editing. Returns null if dismissed.
Future<TaskDraft?> showTaskForm(BuildContext context, {Task? task}) {
  return showModalBottomSheet<TaskDraft>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => TaskFormSheet(task: task),
  );
}

class TaskFormSheet extends StatefulWidget {
  const TaskFormSheet({super.key, this.task});
  final Task? task;

  @override
  State<TaskFormSheet> createState() => _TaskFormSheetState();
}

class _TaskFormSheetState extends State<TaskFormSheet>
    with WidgetsBindingObserver, LifecycleObserverMixin<TaskFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _description = TextEditingController(text: widget.task?.description);
  late int _priority = widget.task?.priority ?? 1;
  late String? _dueDate = widget.task?.dueDate;

  @override
  String get screenName => 'TaskForm';

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dueDate ?? '') ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = picked.toIso8601String().substring(0, 10));
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      TaskDraft(_title.text.trim(), _description.text.trim(), _priority, _dueDate),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Keeps the fields above the on-screen keyboard.
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.task == null ? 'Add task' : 'Edit task',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _title,
                autofocus: true,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: Validators.title,
              ),
              TextFormField(
                controller: _description,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description (optional)'),
              ),
              SegmentedButton<int>(
                segments: [
                  for (var i = 0; i < Task.priorityLabels.length; i++)
                    ButtonSegment(value: i, label: Text(Task.priorityLabels[i])),
                ],
                selected: {_priority},
                onSelectionChanged: (value) => setState(() => _priority = value.first),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event),
                    label: Text(_dueDate == null ? 'Set due date' : 'Due $_dueDate'),
                  ),
                  if (_dueDate != null)
                    IconButton(
                      tooltip: 'Clear date',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _dueDate = null),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton(onPressed: _save, child: const Text('Save task')),
            ],
          ),
        ),
      ),
    );
  }
}

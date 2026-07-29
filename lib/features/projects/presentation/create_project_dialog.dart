import 'package:flutter/material.dart';
import 'package:project_planner/features/projects/domain/project_repository.dart';

class CreateProjectDialog extends StatefulWidget {
  const CreateProjectDialog({super.key, required this.repository});

  final ProjectRepository repository;

  @override
  State<CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<CreateProjectDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _clientController = TextEditingController();
  final _managerController = TextEditingController();
  final _sponsorController = TextEditingController();
  final _descriptionController = TextEditingController();
  DateTime _startDate = DateTime.now();
  DateTime? _targetEndDate;

  @override
  void dispose() {
    _nameController.dispose();
    _clientController.dispose();
    _managerController.dispose();
    _sponsorController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool target}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: target ? (_targetEndDate ?? _startDate) : _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (selected == null) return;
    setState(() {
      if (target) {
        _targetEndDate = selected;
      } else {
        _startDate = selected;
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final project = widget.repository.createProject(
      name: _nameController.text,
      startDate: _startDate,
      targetEndDate: _targetEndDate,
    );
    Navigator.of(context).pop(project);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create a guided project'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'We’ll create the six delivery stages, gate checklists and project folder structure automatically.',
                ),
                const SizedBox(height: 18),
                TextFormField(
                  key: const Key('project-name-field'),
                  controller: _nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Project name',
                    hintText: 'e.g. Website Relaunch',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a project name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _clientController,
                  decoration: const InputDecoration(
                    labelText: 'Client or business area',
                    hintText: 'e.g. BluShift Operations',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _managerController,
                        decoration: const InputDecoration(
                          labelText: 'Project manager',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _sponsorController,
                        decoration: const InputDecoration(
                          labelText: 'Project sponsor',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Objective / description',
                  ),
                ),
                const SizedBox(height: 16),
                _DateField(
                  label: 'Project start',
                  value: formatDate(_startDate),
                  onTap: () => _pickDate(target: false),
                ),
                const SizedBox(height: 12),
                _DateField(
                  label: 'Target end (optional)',
                  value: _targetEndDate == null
                      ? 'Not set'
                      : formatDate(_targetEndDate!),
                  onTap: () => _pickDate(target: true),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Working calendar: Monday–Friday',
                  style: TextStyle(color: Color(0xFF68748A)),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('submit-project-button'),
          onPressed: _submit,
          child: const Text('Create project workspace'),
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(value),
      ),
    );
  }
}

String formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

import 'package:flutter/material.dart';
import 'package:project_planner/core/theme/app_theme.dart';
import 'package:project_planner/features/timeline/domain/plan_task.dart';

/// The two-way feedback thread on a task. Renders existing notes and lets the
/// current person post a new one. Notes are held locally and surfaced via
/// [onChanged]; the caller persists them when the card is saved.
class TaskActivityThread extends StatefulWidget {
  const TaskActivityThread({
    super.key,
    required this.notes,
    required this.authorName,
    required this.onChanged,
  });

  final List<TaskNote> notes;
  final String authorName;
  final ValueChanged<List<TaskNote>> onChanged;

  @override
  State<TaskActivityThread> createState() => _TaskActivityThreadState();
}

class _TaskActivityThreadState extends State<TaskActivityThread> {
  late List<TaskNote> _notes;
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _notes = [...widget.notes];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _post() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final now = DateTime.now();
    final note = TaskNote(
      id: 'note-${now.microsecondsSinceEpoch}',
      author: widget.authorName,
      createdAt: now,
      text: text,
    );
    setState(() {
      _notes = [..._notes, note];
      _controller.clear();
    });
    widget.onChanged(_notes);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BluShift.wash,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BluShift.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('ACTIVITY & FEEDBACK', style: BluShift.sectionLabel),
          const SizedBox(height: 12),
          if (_notes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'No updates yet. Post progress or a question for the team.',
                style: TextStyle(color: BluShift.muted),
              ),
            )
          else
            for (final note in _notes) _NoteTile(note: note),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('activity-note-field'),
                  controller: _controller,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Add an update or feedback…',
                  ),
                  onSubmitted: (_) => _post(),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                key: const Key('activity-post-button'),
                onPressed: _post,
                child: const Text('Post'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note});

  final TaskNote note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: BluShift.lightBlue,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              note.author.isEmpty ? '?' : note.author.characters.first.toUpperCase(),
              style: const TextStyle(
                color: BluShift.blueDark,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      note.author,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: BluShift.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _stamp(note.createdAt),
                      style: BluShift.mono.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: BluShift.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(note.text, style: const TextStyle(color: BluShift.body)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _stamp(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${months[d.month - 1]} · $hh:$mm';
  }
}

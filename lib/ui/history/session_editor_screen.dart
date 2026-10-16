import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/exercise.dart';
import '../../models/instrument.dart';
import '../../models/practice_session.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_format.dart';
import '../../viewmodels/history_view_model.dart';
import '../widgets/gradient_background.dart';

/// Add a session you did off-app, or edit/correct an existing one.
///
/// [existing] null → "add" mode (manual back-dated entry); non-null → "edit".
/// [filter] scopes the exercise picker to the tracked instrument, but an
/// existing session's exercise is always shown even if outside that filter.
class SessionEditorScreen extends StatefulWidget {
  const SessionEditorScreen({super.key, required this.filter, this.existing});

  final InstrumentFilter filter;
  final PracticeSession? existing;

  @override
  State<SessionEditorScreen> createState() => _SessionEditorScreenState();
}

/// Keeps a number field inside its range as it is typed — seconds stop at 59,
/// so "90 seconds" can never be entered where a minute and a half was meant.
class _MaxValueFormatter extends TextInputFormatter {
  const _MaxValueFormatter(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final value = int.tryParse(newValue.text);
    if (value == null || value > max) return oldValue;
    return newValue;
  }
}

class _SessionEditorScreenState extends State<SessionEditorScreen> {
  late String _exerciseId;
  late DateTime _when;
  late final TextEditingController _minutes;
  late final TextEditingController _seconds;
  late final TextEditingController _note;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final options = _exerciseOptions();
    _exerciseId = existing?.exerciseId ?? options.first.id;
    _when = existing?.startedAt ?? DateTime.now();
    // Add mode starts empty rather than at "0": a zero sitting in the field is
    // something to delete before typing, every single time.
    final dur = existing?.duration;
    _minutes = TextEditingController(text: dur == null ? '' : '${dur.inMinutes}');
    _seconds = TextEditingController(
      text: dur == null ? '' : '${dur.inSeconds.remainder(60)}',
    );
    _note = TextEditingController(text: existing?.note ?? '');
  }

  @override
  void dispose() {
    _minutes.dispose();
    _seconds.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Exercises offered in the picker: the instrument's catalogue, plus the
  /// existing session's exercise if it falls outside the current filter.
  List<Exercise> _exerciseOptions() {
    final options = exercisesFor(widget.filter);
    final existingId = widget.existing?.exerciseId;
    if (existingId != null && !options.any((e) => e.id == existingId)) {
      final ex = exerciseById(existingId);
      if (ex != null) return [ex, ...options];
    }
    return options;
  }

  int get _durationSeconds {
    final m = int.tryParse(_minutes.text.trim()) ?? 0;
    final s = int.tryParse(_seconds.text.trim()) ?? 0;
    return m * 60 + s;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _when.isAfter(now) ? now : _when,
      firstDate: DateTime(now.year - 5),
      lastDate: now, // no future-dated sessions
    );
    if (picked == null) return;
    setState(() {
      _when = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _when.hour,
        _when.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (picked == null) return;
    final chosen = DateTime(
      _when.year,
      _when.month,
      _when.day,
      picked.hour,
      picked.minute,
    );
    // Say so here rather than at save: the date picker already refuses future
    // days, and being told about a bad time only after filling in the rest of
    // the form means going back for it.
    if (chosen.isAfter(DateTime.now())) {
      _toast("That's still ahead — pick a time you've already practiced.");
      return;
    }
    setState(() => _when = chosen);
  }

  Future<void> _save() async {
    final seconds = _durationSeconds;
    if (seconds <= 0) {
      _toast('Enter a duration greater than zero.');
      return;
    }
    if (seconds > PracticeSession.maxDurationSeconds) {
      _toast('That is over 12 hours — check the minutes.');
      return;
    }
    if (_when.isAfter(DateTime.now())) {
      _toast("That time is in the future — pick when you actually practiced.");
      return;
    }

    final history = context.read<HistoryViewModel>();
    final session = PracticeSession(
      id: widget.existing?.id,
      exerciseId: _exerciseId,
      durationSeconds: seconds,
      startedAt: _when,
      note: _note.text.trim(),
    );

    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await history.update(session);
      } else {
        await history.add(session);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _toast("Couldn't save. Try again.");
      }
    }
  }

  Future<void> _delete() async {
    final id = widget.existing?.id;
    if (id == null) return;
    final history = context.read<HistoryViewModel>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this session?'),
        content: const Text('This removes it from your history for good.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.gap),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _saving = true);
    try {
      await history.delete(id);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _toast("Couldn't delete. Try again.");
      }
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final options = _exerciseOptions();

    // Own opaque backdrop so this pushed route covers the screen behind it during
    // the navigation transition (transparent scaffolds otherwise overlap).
    return GradientBackground(
      animate: false,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? 'Edit session' : 'Add session'),
          actions: [
            if (_isEdit)
              IconButton(
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Delete',
              ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _label(theme, 'EXERCISE'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _exerciseId,
                isExpanded: true,
                dropdownColor: const Color(0xFF160B2E),
                decoration: _fieldDecoration(),
                items: [
                  for (final ex in options)
                    DropdownMenuItem(value: ex.id, child: Text(ex.name)),
                ],
                onChanged: _saving
                    ? null
                    : (value) {
                        if (value != null) setState(() => _exerciseId = value);
                      },
              ),
              const SizedBox(height: 24),
              _label(theme, 'DURATION'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _numberField(_minutes, 'min', maxDigits: 4)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _numberField(_seconds, 'sec',
                        maxDigits: 2, maxValue: 59),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _label(theme, 'WHEN'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _pickerTile(
                      icon: Icons.calendar_today_outlined,
                      label: friendlyDate(_when),
                      onTap: _saving ? null : _pickDate,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _pickerTile(
                      icon: Icons.schedule,
                      label: hhmm(_when),
                      onTap: _saving ? null : _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _label(theme, 'NOTE (OPTIONAL)'),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                enabled: !_saving,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: _fieldDecoration(hint: 'What did you work on?'),
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEdit ? 'Save changes' : 'Add session'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(ThemeData theme, String text) => Text(
    text,
    style: theme.textTheme.labelSmall?.copyWith(
      color: AppColors.violet,
      letterSpacing: 2,
    ),
  );

  InputDecoration _fieldDecoration({String? hint}) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: AppColors.card,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.cardBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.cardBorder),
    ),
  );

  Widget _numberField(
    TextEditingController controller,
    String suffix, {
    required int maxDigits,
    int? maxValue,
  }) {
    return TextField(
      controller: controller,
      enabled: !_saving,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        if (maxValue != null) _MaxValueFormatter(maxValue),
      ],
      // The unit as a suffix icon, not suffixText: suffixText only shows once
      // the field has focus or text, which left an empty seconds box reading
      // as a bare "0".
      decoration: _fieldDecoration(hint: '0').copyWith(
        suffixIcon: Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Text(suffix, style: const TextStyle(color: Colors.white60)),
        ),
        suffixIconConstraints: const BoxConstraints(),
        counterText: '',
      ),
      maxLength: maxDigits,
    );
  }

  Widget _pickerTile({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.violet),
            const SizedBox(width: 10),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

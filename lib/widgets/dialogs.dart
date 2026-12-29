import 'dart:async';
import 'package:flutter/material.dart';
import '../logic/syllabus_parser.dart';
import '../models/study_models.dart';

Future<void> showSettingsDialog(
  BuildContext context, {
  required String lang,
  required String apiKey,
  required TimeOfDay startTime,
  required void Function(String newKey, TimeOfDay newTime) onSave,
}) {
  final keyCtrl = TextEditingController(text: apiKey);
  var pickedTime = startTime;
  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(lang == 'bn' ? 'সেটিংস' : 'Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(lang == 'bn' ? 'পড়া শুরুর সময়' : 'Daily start time'),
              trailing: TextButton(
                onPressed: () async {
                  final t = await showTimePicker(context: ctx, initialTime: pickedTime);
                  if (t != null) setS(() => pickedTime = t);
                },
                child: Text(pickedTime.format(ctx), style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: keyCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: lang == 'bn' ? 'Gemini API Key (AI ছবির জন্য)' : 'Gemini API key (for AI photo reading)',
                hintText: 'AIza...',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(lang == 'bn' ? 'বাতিল' : 'Cancel')),
          FilledButton(
            onPressed: () {
              onSave(keyCtrl.text.trim(), pickedTime);
              Navigator.of(ctx).pop();
            },
            child: Text(lang == 'bn' ? 'সেভ' : 'Save'),
          ),
        ],
      ),
    ),
  );
}

Future<List<Chapter>?> showPasteTocSheet(BuildContext context, String lang) {
  final ctrl = TextEditingController();
  return showModalBottomSheet<List<Chapter>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(left: 20, right: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(lang == 'bn' ? 'সূচিপত্র পেস্ট করুন' : 'Paste Table of Contents', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            maxLines: 6,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Chapter 1: Intro ... 1-24\nChapter 2: Core ... 25-60',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(parseSyllabusText(ctrl.text)),
            child: Text(lang == 'bn' ? 'শনাক্ত করুন' : 'Detect Chapters'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showChapterEditorSheet(
  BuildContext context, {
  required String lang,
  required StudyPlan plan,
  required VoidCallback onChanged,
}) {
  final titleCtrl = TextEditingController(text: plan.bookTitle);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.78,
        child: Padding(
          padding: EdgeInsets.only(left: 16, right: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(lang == 'bn' ? 'অধ্যায় এডিট' : 'Edit Chapters', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final last = plan.chapters.isEmpty ? 0 : plan.chapters.map((c) => c.endPage).reduce((a, b) => a > b ? a : b);
                      setS(() => plan.chapters.add(Chapter(id: 'ch_${DateTime.now().millisecondsSinceEpoch}', title: 'Chapter ${plan.chapters.length + 1}', startPage: last + 1, endPage: last + 20)));
                      onChanged();
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(lang == 'bn' ? 'যোগ' : 'Add'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: titleCtrl,
                      decoration: InputDecoration(labelText: lang == 'bn' ? 'বইয়ের নাম' : 'Book title', border: const OutlineInputBorder(), isDense: true),
                      onChanged: (v) { plan.bookTitle = v; onChanged(); },
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: plan.categoryOverride,
                    items: [
                      const DropdownMenuItem(value: 'auto', child: Text('Auto')),
                      ...StudyCategory.values.map((c) => DropdownMenuItem(value: c.id, child: Text(c.label(lang)))),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setS(() => plan.categoryOverride = v);
                      onChanged();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: plan.chapters.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final ch = plan.chapters[i];
                    return Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey('t_${ch.id}'),
                                    initialValue: ch.title,
                                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                    onChanged: (v) { ch.title = v.trim(); onChanged(); },
                                  ),
                                ),
                                IconButton(
                                  onPressed: () { setS(() => plan.chapters.removeAt(i)); onChanged(); },
                                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey('s_${ch.id}'),
                                    initialValue: '${ch.startPage}',
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(labelText: lang == 'bn' ? 'শুরু' : 'Start', isDense: true, border: const OutlineInputBorder()),
                                    onChanged: (v) { ch.startPage = (int.tryParse(bnToEnDigits(v)) ?? ch.startPage).clamp(1, 5000); if (ch.endPage < ch.startPage) ch.endPage = ch.startPage; onChanged(); },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey('e_${ch.id}'),
                                    initialValue: '${ch.endPage}',
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(labelText: lang == 'bn' ? 'শেষ' : 'End', isDense: true, border: const OutlineInputBorder()),
                                    onChanged: (v) { ch.endPage = (int.tryParse(bnToEnDigits(v)) ?? ch.endPage).clamp(ch.startPage, 5000); onChanged(); },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text('${ch.pages}p', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(lang == 'bn' ? 'ঠিক আছে' : 'Done')),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showSavedPlansSheet(
  BuildContext context, {
  required String lang,
  required List<StudyPlan> saved,
  required ValueChanged<StudyPlan> onLoad,
  required ValueChanged<String> onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(lang == 'bn' ? 'সেভ করা প্ল্যান' : 'Saved Plans', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (saved.isEmpty)
              Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Center(child: Text(lang == 'bn' ? 'কোনো প্ল্যান সেভ নেই' : 'No saved plans yet.')))
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: saved.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final p = saved[i];
                    final cat = resolveCategory(p);
                    return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Theme.of(ctx).colorScheme.outlineVariant)),
                      title: Text('${cat.icon} ${p.bookTitle.isEmpty ? "StudyPace" : p.bookTitle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${p.chapters.fold<int>(0, (s, c) => s + c.pages)}p · ${p.targetDays}d'),
                      onTap: () { Navigator.of(ctx).pop(); onLoad(p.copy()); },
                      trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () { onDelete(p.id); setS(() {}); }),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showFocusTimerDialog(BuildContext context, {required String lang, String? taskLabel}) =>
    showDialog<void>(context: context, builder: (_) => _TimerDialog(lang: lang, taskLabel: taskLabel));

class _TimerDialog extends StatefulWidget {
  const _TimerDialog({required this.lang, this.taskLabel});
  final String lang;
  final String? taskLabel;

  @override
  State<_TimerDialog> createState() => _TimerDialogState();
}

class _TimerDialogState extends State<_TimerDialog> {
  Timer? _t;
  int _min = 25;
  int _sec = 1500;
  bool _on = false;

  void _set(int m) { _t?.cancel(); setState(() { _min = m; _sec = m * 60; _on = false; }); }
  void _toggle() {
    if (_on) { _t?.cancel(); setState(() => _on = false); return; }
    setState(() => _on = true);
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_sec <= 1) { t.cancel(); if (mounted) setState(() { _sec = 0; _on = false; }); }
      else { if (mounted) setState(() => _sec--); }
    });
  }

  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final mm = (_sec ~/ 60).toString().padLeft(2, '0');
    final ss = (_sec % 60).toString().padLeft(2, '0');
    return AlertDialog(
      title: Text(widget.lang == 'bn' ? 'ফোকাস টাইমার' : 'Focus Timer'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.taskLabel != null) Text(widget.taskLabel!, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            ChoiceChip(label: const Text('25m'), selected: _min == 25, onSelected: (_) => _set(25)),
            ChoiceChip(label: const Text('50m'), selected: _min == 50, onSelected: (_) => _set(50)),
            ChoiceChip(label: const Text('10m'), selected: _min == 10, onSelected: (_) => _set(10)),
          ]),
          const SizedBox(height: 12),
          Text('$mm:$ss', style: Theme.of(context).textTheme.displayMedium?.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => _set(_min), child: Text(widget.lang == 'bn' ? 'রিসেট' : 'Reset')),
        FilledButton(onPressed: _toggle, child: Text(_on ? (widget.lang == 'bn' ? 'বিরাম' : 'Pause') : (widget.lang == 'bn' ? 'শুরু' : 'Start'))),
      ],
    );
  }
}

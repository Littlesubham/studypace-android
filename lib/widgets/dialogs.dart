import 'dart:async';
import 'package:flutter/material.dart';
import '../logic/syllabus_parser.dart';
import '../models/study_models.dart';

Future<List<Chapter>?> showPasteTocSheet(BuildContext context) {
  final controller = TextEditingController();
  return showModalBottomSheet<List<Chapter>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('সূচিপত্র পেস্ট করুন', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(
            'বাংলা বা ইংরেজি সংখ্যায় অধ্যায় ও পৃষ্ঠা নম্বর লিখুন',
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            maxLines: 7,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'অধ্যায় ১: মুঘল সাম্রাজ্য ... ১-৩০\nChapter 2: British Expansion ... 31-80',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              final parsed = parseSyllabusText(controller.text);
              Navigator.of(ctx).pop(parsed);
            },
            child: const Text('বিশ্লেষণ করুন'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showChapterEditorSheet(
  BuildContext context, {
  required StudyPlan plan,
  required VoidCallback onChanged,
}) {
  final titleCtrl = TextEditingController(text: plan.bookTitle);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'অধ্যায় ও পৃষ্ঠা এডিট',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        final last = plan.chapters.isEmpty
                            ? 0
                            : plan.chapters.map((c) => c.endPage).reduce((a, b) => a > b ? a : b);
                        setSheetState(() {
                          plan.chapters.add(Chapter(
                            id: 'ch_${DateTime.now().millisecondsSinceEpoch}',
                            title: 'অধ্যায় ${plan.chapters.length + 1}',
                            startPage: last + 1,
                            endPage: last + 20,
                          ));
                        });
                        onChanged();
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('যোগ'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'বই / বিষয়ের নাম',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (v) {
                          plan.bookTitle = v;
                          onChanged();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: plan.startDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2032),
                        );
                        if (picked != null) {
                          setSheetState(() => plan.startDate = picked);
                          onChanged();
                        }
                      },
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text('${plan.startDate.day}/${plan.startDate.month}'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: plan.chapters.isEmpty
                      ? const Center(child: Text('উপরের "+ যোগ" বাটনে ক্লিক করে অধ্যায় দিন'))
                      : ListView.separated(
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
                                            decoration: const InputDecoration(
                                              labelText: 'অধ্যায়',
                                              isDense: true,
                                              border: OutlineInputBorder(),
                                            ),
                                            onChanged: (v) {
                                              ch.title = v.trim();
                                              onChanged();
                                            },
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () {
                                            setSheetState(() => plan.chapters.removeAt(i));
                                            onChanged();
                                          },
                                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            key: ValueKey('s_${ch.id}'),
                                            initialValue: '${ch.startPage}',
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              labelText: 'শুরু পৃ.',
                                              isDense: true,
                                              border: OutlineInputBorder(),
                                            ),
                                            onChanged: (v) {
                                              final parsed = int.tryParse(bnToEnDigits(v)) ?? ch.startPage;
                                              ch.startPage = parsed.clamp(1, 5000);
                                              if (ch.endPage < ch.startPage) ch.endPage = ch.startPage;
                                              onChanged();
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextFormField(
                                            key: ValueKey('e_${ch.id}'),
                                            initialValue: '${ch.endPage}',
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              labelText: 'শেষ পৃ.',
                                              isDense: true,
                                              border: OutlineInputBorder(),
                                            ),
                                            onChanged: (v) {
                                              final parsed = int.tryParse(bnToEnDigits(v)) ?? ch.endPage;
                                              ch.endPage = parsed.clamp(ch.startPage, 5000);
                                              onChanged();
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text('${ch.pages} পৃ.', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('ঠিক আছে'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showSavedPlansSheet(
  BuildContext context, {
  required List<StudyPlan> saved,
  required ValueChanged<StudyPlan> onLoad,
  required ValueChanged<String> onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('সেভ করা প্ল্যান', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (saved.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('এখনো কোনো প্ল্যান সেভ করা হয়নি।')),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: saved.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final p = saved[i];
                      final cat = resolveCategory(p);
                      final totalP = p.chapters.fold<int>(0, (s, c) => s + c.pages);
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Theme.of(ctx).colorScheme.outlineVariant),
                        ),
                        title: Text('${cat.icon} ${p.bookTitle.isEmpty ? "নামবিহীন প্ল্যান" : p.bookTitle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('$totalP পৃষ্ঠা · ${p.targetDays} দিন · ${p.hoursPerDay} ঘ./দিন'),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          onLoad(p.copy());
                        },
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () {
                            onDelete(p.id);
                            setSheetState(() {});
                          },
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> showFocusTimerDialog(BuildContext context, {String? taskLabel}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _FocusTimerDialog(taskLabel: taskLabel),
  );
}

class _FocusTimerDialog extends StatefulWidget {
  const _FocusTimerDialog({this.taskLabel});
  final String? taskLabel;

  @override
  State<_FocusTimerDialog> createState() => _FocusTimerDialogState();
}

class _FocusTimerDialogState extends State<_FocusTimerDialog> {
  Timer? _timer;
  int _selectedMin = 25;
  int _remainSec = 25 * 60;
  bool _running = false;

  void _setPreset(int min) {
    _timer?.cancel();
    setState(() {
      _selectedMin = min;
      _remainSec = min * 60;
      _running = false;
    });
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remainSec <= 1) {
        t.cancel();
        if (mounted) {
          setState(() {
            _remainSec = 0;
            _running = false;
          });
        }
      } else {
        if (mounted) setState(() => _remainSec--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mm = (_remainSec ~/ 60).toString().padLeft(2, '0');
    final ss = (_remainSec % 60).toString().padLeft(2, '0');
    return AlertDialog(
      title: const Text('ফোকাস টাইমার'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.taskLabel != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(widget.taskLabel!, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            ),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(label: const Text('25 মি.'), selected: _selectedMin == 25, onSelected: (_) => _setPreset(25)),
              ChoiceChip(label: const Text('50 মি.'), selected: _selectedMin == 50, onSelected: (_) => _setPreset(50)),
              ChoiceChip(label: const Text('বিরতি'), selected: _selectedMin == 10, onSelected: (_) => _setPreset(10)),
            ],
          ),
          const SizedBox(height: 16),
          Text('$mm:$ss', style: Theme.of(context).textTheme.displayMedium?.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => _setPreset(_selectedMin), child: const Text('রিসেট')),
        FilledButton(onPressed: _toggle, child: Text(_running ? 'বিরাম' : 'শুরু করুন')),
      ],
    );
  }
}

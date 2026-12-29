import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../logic/syllabus_parser.dart';
import '../models/study_models.dart';
import '../widgets/dialogs.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({
    super.key,
    required this.plan,
    required this.onPlanChanged,
    required this.onSavePlan,
  });

  final StudyPlan plan;
  final VoidCallback onPlanChanged;
  final VoidCallback onSavePlan;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  String _filter = 'all';

  StudyPlan get plan => widget.plan;

  Future<void> _share(BuiltSchedule schedule) async {
    final text = buildShareText(plan, schedule);
    await SharePlus.instance.share(
      ShareParams(text: text, subject: plan.bookTitle.isEmpty ? 'StudyPace Routine' : plan.bookTitle),
    );
  }

  Future<void> _copy(BuiltSchedule schedule) async {
    await Clipboard.setData(ClipboardData(text: buildShareText(plan, schedule)));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('রুটিন কপি হয়েছে!'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final schedule = buildSchedule(plan);

    var donePages = 0;
    for (final d in schedule.days) {
      for (final t in d.tasks) {
        if (plan.completedKeys.contains(t.taskKey)) donePages += t.pages;
      }
    }
    final pct = schedule.totalPages > 0 ? (donePages / schedule.totalPages).clamp(0.0, 1.0) : 0.0;

    final visibleDays = schedule.days.where((d) {
      if (d.tasks.isEmpty) return false;
      final allDone = d.tasks.every((t) => plan.completedKeys.contains(t.taskKey));
      if (_filter == 'pending' && allDone) return false;
      if (_filter == 'done' && !allDone) return false;
      return true;
    }).toList();

    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('রুটিন টাইমলাইন'),
        actions: [
          IconButton(
            tooltip: 'সেভ করুন',
            icon: const Icon(Icons.bookmark_add_outlined),
            onPressed: () {
              widget.onSavePlan();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('প্ল্যান সেভ হয়েছে!'), behavior: SnackBarBehavior.floating),
              );
            },
          ),
          IconButton(
            tooltip: 'কপি করুন',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () => _copy(schedule),
          ),
          IconButton(
            tooltip: 'শেয়ার করুন',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => _share(schedule),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Summary Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    backgroundColor: cs.primaryContainer,
                                    side: BorderSide.none,
                                    label: Text('${schedule.category.icon} ${schedule.category.label}', style: TextStyle(fontSize: 12, color: cs.onPrimaryContainer, fontWeight: FontWeight.w600)),
                                  ),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(schedule.priority.label, style: const TextStyle(fontSize: 12)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                plan.bookTitle.isEmpty ? 'স্টাডি রুটিন' : plan.bookTitle,
                                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${schedule.totalPages} পৃষ্ঠা · ${plan.targetDays} দিন · দৈনিক ${plan.hoursPerDay} ঘ. লক্ষ্য',
                                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('${(pct * 100).round()}%', style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: cs.primary)),
                            Text('$donePages/${schedule.totalPages} পৃ.', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(value: pct, minHeight: 8),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            children: [
                              ChoiceChip(label: const Text('সব দিন'), visualDensity: VisualDensity.compact, selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
                              ChoiceChip(label: const Text('বাকি'), visualDensity: VisualDensity.compact, selected: _filter == 'pending', onSelected: (_) => setState(() => _filter = 'pending')),
                              ChoiceChip(label: const Text('সম্পন্ন'), visualDensity: VisualDensity.compact, selected: _filter == 'done', onSelected: (_) => setState(() => _filter = 'done')),
                            ],
                          ),
                        ),
                        if (plan.completedKeys.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              setState(() => plan.completedKeys.clear());
                              widget.onPlanChanged();
                            },
                            child: const Text('রিসেট'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            if (visibleDays.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: Text('এই ফিল্টারে কোনো দিন পাওয়া যায়নি।')),
              )
            else
              ...visibleDays.map((d) {
                final isToday = d.date.year == now.year && d.date.month == now.month && d.date.day == now.day;
                final allDone = d.tasks.every((t) => plan.completedKeys.contains(t.taskKey));
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isToday ? cs.primary : cs.outlineVariant,
                        width: isToday ? 1.6 : 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text('দিন ${d.dayNum}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              const SizedBox(width: 8),
                              Text(formatDateBn(d.date), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              if (isToday) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(99)),
                                  child: Text('আজ', style: TextStyle(color: cs.onPrimary, fontSize: 11, fontWeight: FontWeight.w600)),
                                ),
                              ],
                              if (allDone) ...[
                                const SizedBox(width: 6),
                                Icon(Icons.check_circle, size: 16, color: Colors.green.shade600),
                              ],
                              const Spacer(),
                              Text('${d.pages} পৃ. · ${formatDurationBn(d.minutes)}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...d.tasks.map((t) {
                            final checked = plan.completedKeys.contains(t.taskKey);
                            return CheckboxListTile(
                              value: checked,
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    plan.completedKeys.add(t.taskKey);
                                  } else {
                                    plan.completedKeys.remove(t.taskKey);
                                  }
                                });
                                widget.onPlanChanged();
                              },
                              title: Text(
                                t.partLabel != null ? '${t.chapterTitle} (${t.partLabel})' : t.chapterTitle,
                                style: TextStyle(
                                  decoration: checked ? TextDecoration.lineThrough : null,
                                  color: checked ? cs.onSurfaceVariant : cs.onSurface,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              subtitle: Text('পৃষ্ঠা ${t.startPage}–${t.endPage} (${t.pages} পৃ.) · ${formatDurationBn(t.minutes)}'),
                              secondary: IconButton(
                                tooltip: 'টাইমার শুরু করুন',
                                icon: const Icon(Icons.play_arrow_rounded),
                                onPressed: () => showFocusTimerDialog(context, taskLabel: t.chapterTitle),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

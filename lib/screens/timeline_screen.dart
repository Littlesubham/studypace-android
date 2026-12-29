import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../logic/pdf_exporter.dart';
import '../logic/syllabus_parser.dart';
import '../models/study_models.dart';
import '../widgets/dialogs.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({
    super.key,
    required this.plan,
    required this.lang,
    required this.startTime,
    required this.onPlanChanged,
    required this.onSavePlan,
  });

  final StudyPlan plan;
  final String lang;
  final TimeOfDay startTime;
  final VoidCallback onPlanChanged;
  final VoidCallback onSavePlan;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  String _filter = 'all';
  bool _exportingPdf = false;

  StudyPlan get plan => widget.plan;
  bool get isBn => widget.lang == 'bn';

  Future<void> _exportPdf(BuiltSchedule schedule) async {
    setState(() => _exportingPdf = true);
    try {
      await exportAndSharePdf(plan: plan, schedule: schedule, lang: widget.lang);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF error: $e'), behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final schedule = buildSchedule(plan, startHour: widget.startTime.hour, startMinute: widget.startTime.minute);

    var donePages = 0;
    for (final d in schedule.days) {
      for (final t in d.tasks) {
        if (plan.completedKeys.contains(t.taskKey)) donePages += t.pages;
      }
    }
    final pct = schedule.totalPages > 0 ? (donePages / schedule.totalPages).clamp(0.0, 1.0) : 0.0;
    final now = DateTime.now();

    final visibleDays = schedule.days.where((d) {
      if (d.tasks.isEmpty) return false;
      final done = d.tasks.every((t) => plan.completedKeys.contains(t.taskKey));
      if (_filter == 'pending' && done) return false;
      if (_filter == 'done' && !done) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isBn ? 'রুটিন টাইমলাইন' : 'Routine Timeline'),
        actions: [
          IconButton(
            tooltip: isBn ? 'এডিট' : 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showChapterEditorSheet(context, lang: widget.lang, plan: plan, onChanged: () { setState(() {}); widget.onPlanChanged(); }),
          ),
          IconButton(
            tooltip: 'PDF',
            icon: _exportingPdf
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _exportingPdf ? null : () => _exportPdf(schedule),
          ),
          IconButton(
            tooltip: isBn ? 'সেভ' : 'Save',
            icon: const Icon(Icons.bookmark_add_outlined),
            onPressed: () {
              widget.onSavePlan();
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(isBn ? 'সেভ হয়েছে!' : 'Saved!'), behavior: SnackBarBehavior.floating));
            },
          ),
          IconButton(
            tooltip: isBn ? 'শেয়ার' : 'Share',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => SharePlus.instance.share(
              ShareParams(text: buildShareText(plan, schedule, widget.lang), subject: plan.bookTitle.isEmpty ? 'StudyPace' : plan.bookTitle),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: cs.outlineVariant)),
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
                              Wrap(spacing: 6, runSpacing: 4, children: [
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: cs.primaryContainer,
                                  side: BorderSide.none,
                                  label: Text('${schedule.category.icon} ${schedule.category.label(widget.lang)}', style: TextStyle(fontSize: 12, color: cs.onPrimaryContainer, fontWeight: FontWeight.w600)),
                                ),
                                Chip(visualDensity: VisualDensity.compact, label: Text(schedule.priority.label(widget.lang), style: const TextStyle(fontSize: 12))),
                              ]),
                              const SizedBox(height: 6),
                              Text(plan.bookTitle.isEmpty ? 'StudyPace' : plan.bookTitle, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                              Text('${schedule.totalPages} ${isBn ? 'পৃ.' : 'pgs'} · ${plan.targetDays} ${isBn ? 'দিন' : 'days'} · ${plan.hoursPerDay}h/${isBn ? 'দিন' : 'day'}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                            ],
                          ),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('${(pct * 100).round()}%', style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: cs.primary)),
                          Text('$donePages/${schedule.totalPages}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        ]),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: pct, minHeight: 8)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, children: [
                      ChoiceChip(label: Text(isBn ? 'সব' : 'All'), visualDensity: VisualDensity.compact, selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
                      ChoiceChip(label: Text(isBn ? 'বাকি' : 'Pending'), visualDensity: VisualDensity.compact, selected: _filter == 'pending', onSelected: (_) => setState(() => _filter = 'pending')),
                      ChoiceChip(label: Text(isBn ? 'সম্পন্ন' : 'Done'), visualDensity: VisualDensity.compact, selected: _filter == 'done', onSelected: (_) => setState(() => _filter = 'done')),
                    ]),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            ...visibleDays.map((d) {
              final isToday = d.date.year == now.year && d.date.month == now.month && d.date.day == now.day;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: isToday ? cs.primary : cs.outlineVariant, width: isToday ? 1.6 : 1)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Text('${isBn ? 'দিন' : 'Day'} ${d.dayNum}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          const SizedBox(width: 8),
                          Text(formatDate(d.date, widget.lang), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                          const Spacer(),
                          Text('${d.pages} ${isBn ? 'পৃ.' : 'pgs'} · ${formatDuration(d.minutes, widget.lang)}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        ]),
                        const SizedBox(height: 6),
                        ...d.tasks.map((t) {
                          final chk = plan.completedKeys.contains(t.taskKey);
                          final part = t.partNum != null ? ' (${isBn ? 'পর্ব' : 'Part'} ${t.partNum}/${t.partTotal})' : '';
                          return CheckboxListTile(
                            value: chk,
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
                            title: Text('${t.chapterTitle}$part', style: TextStyle(decoration: chk ? TextDecoration.lineThrough : null, fontWeight: FontWeight.w500)),
                            subtitle: Text('p. ${t.startPage}–${t.endPage} (${t.pages} ${isBn ? 'পৃ.' : 'pgs'}) · ${formatDuration(t.minutes, widget.lang)}'),
                            secondary: IconButton(
                              icon: const Icon(Icons.play_arrow_rounded),
                              onPressed: () => showFocusTimerDialog(context, lang: widget.lang, taskLabel: t.chapterTitle),
                            ),
                          );
                        }),
                        if (d.sessions.isNotEmpty) ...[
                          const Divider(height: 16),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: d.sessions.map((b) => b.isBreak
                                ? Text('${b.minutes}m ${isBn ? 'বিরতি' : 'break'}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))
                                : Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(color: cs.surfaceContainerLow, borderRadius: BorderRadius.circular(6), border: Border.all(color: cs.outlineVariant)),
                                    child: Text('${b.start}–${b.end}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                                  )).toList(),
                          ),
                        ],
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

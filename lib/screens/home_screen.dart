import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../logic/syllabus_parser.dart';
import '../models/study_models.dart';
import '../widgets/dialogs.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.plan,
    required this.savedPlans,
    required this.onPlanChanged,
    required this.onOpenTimeline,
    required this.onLoadSaved,
    required this.onDeleteSaved,
  });

  final StudyPlan plan;
  final List<StudyPlan> savedPlans;
  final VoidCallback onPlanChanged;
  final VoidCallback onOpenTimeline;
  final ValueChanged<StudyPlan> onLoadSaved;
  final ValueChanged<String> onDeleteSaved;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Uint8List? _imagePreview;
  String? _pickedFileName;

  StudyPlan get plan => widget.plan;

  Future<void> _pickFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['txt', 'md', 'csv', 'json', 'pdf', 'png', 'jpg', 'jpeg', 'webp'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final ext = (file.extension ?? '').toLowerCase();
      final baseTitle = file.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' ').trim();

      if (['png', 'jpg', 'jpeg', 'webp'].contains(ext)) {
        setState(() {
          _imagePreview = bytes;
          _pickedFileName = file.name;
          if (plan.bookTitle.isEmpty) plan.bookTitle = baseTitle;
        });
        widget.onPlanChanged();
        if (mounted) {
          _toast('ছবি লোড হয়েছে — "এডিট" দিয়ে অধ্যায় ও পৃষ্ঠা যোগ করুন');
        }
        return;
      }

      if (ext == 'pdf') {
        final extracted = extractPrintablePdfText(bytes);
        final parsed = parseSyllabusText(extracted);
        setState(() {
          _imagePreview = null;
          _pickedFileName = file.name;
          plan.bookTitle = baseTitle;
          plan.categoryOverride = 'auto';
          if (parsed.isNotEmpty) {
            plan.chapters = parsed;
            plan.completedKeys.clear();
          }
        });
        widget.onPlanChanged();
        if (mounted) {
          _toast(parsed.isNotEmpty
              ? 'PDF থেকে ${parsed.length}টি অধ্যায় পাওয়া গেছে!'
              : 'PDF লোড হয়েছে — স্ক্যান করা হলে "এডিট" দিয়ে অধ্যায় লিখুন');
        }
        return;
      }

      final text = utf8.decode(bytes, allowMalformed: true);
      if (ext == 'json') {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) {
          final loaded = StudyPlan.fromJson(decoded);
          setState(() {
            _imagePreview = null;
            _pickedFileName = file.name;
            plan.bookTitle = loaded.bookTitle.isEmpty ? baseTitle : loaded.bookTitle;
            plan.chapters = loaded.chapters;
            plan.hoursPerDay = loaded.hoursPerDay;
            plan.targetDays = loaded.targetDays;
            plan.priority = loaded.priority;
            plan.categoryOverride = 'auto';
            plan.completedKeys.clear();
          });
          widget.onPlanChanged();
          if (mounted) _toast('JSON প্ল্যান লোড হয়েছে!');
          return;
        }
      }

      final parsed = parseSyllabusText(text);
      if (parsed.isNotEmpty) {
        setState(() {
          _imagePreview = null;
          _pickedFileName = file.name;
          plan.bookTitle = baseTitle;
          plan.categoryOverride = 'auto';
          plan.chapters = parsed;
          plan.completedKeys.clear();
        });
        widget.onPlanChanged();
        if (mounted) _toast('${parsed.length}টি অধ্যায় অটো-ডিটেক্ট হয়েছে!');
      } else if (mounted) {
        _toast('পৃষ্ঠা নম্বর পাওয়া যায়নি — "টেক্সট পেস্ট" ব্যবহার করুন');
      }
    } catch (e) {
      if (mounted) _toast('ফাইল পড়া যায়নি: $e');
    }
  }

  Future<void> _pasteText() async {
    final parsed = await showPasteTocSheet(context);
    if (parsed == null) return;
    if (parsed.isEmpty) {
      _toast('অধ্যায় ও পৃষ্ঠা নম্বর লিখুন (যেমন: অধ্যায় ১: ভেক্টর 1-24)');
      return;
    }
    setState(() {
      _imagePreview = null;
      _pickedFileName = null;
      plan.chapters = parsed;
      plan.categoryOverride = 'auto';
      if (plan.bookTitle.isEmpty) {
        plan.bookTitle = parsed.first.title.length > 32
            ? parsed.first.title.substring(0, 32)
            : parsed.first.title;
      }
      plan.completedKeys.clear();
    });
    widget.onPlanChanged();
    _toast('${parsed.length}টি অধ্যায় পাওয়া গেছে!');
  }

  void _loadSample(String key) {
    final sample = createSamplePlan(key);
    setState(() {
      _imagePreview = null;
      _pickedFileName = null;
      plan.id = sample.id;
      plan.bookTitle = sample.bookTitle;
      plan.categoryOverride = 'auto';
      plan.chapters = sample.chapters;
      plan.hoursPerDay = sample.hoursPerDay;
      plan.targetDays = sample.targetDays;
      plan.priority = sample.priority;
      plan.completedKeys.clear();
    });
    widget.onPlanChanged();
    _toast('${sample.bookTitle} লোড হয়েছে');
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final schedule = buildSchedule(plan);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.menu_book_rounded, size: 22),
            SizedBox(width: 8),
            Text('StudyPace', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ফোকাস টাইমার',
            icon: const Icon(Icons.timer_outlined),
            onPressed: () => showFocusTimerDialog(context),
          ),
          Badge(
            isLabelVisible: widget.savedPlans.isNotEmpty,
            label: Text('${widget.savedPlans.length}'),
            child: IconButton(
              tooltip: 'সেভ করা প্ল্যান',
              icon: const Icon(Icons.bookmarks_outlined),
              onPressed: () => showSavedPlansSheet(
                context,
                saved: widget.savedPlans,
                onLoad: widget.onLoadSaved,
                onDelete: widget.onDeleteSaved,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'সহজ স্টাডি রুটিন বানান',
                    textAlign: TextAlign.center,
                    style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Upload your Table of Contents, pick daily hours & target days.',
                    textAlign: TextAlign.center,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 18),

                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: cs.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // OPTION 1: Upload Table of Contents
                          Row(
                            children: [
                              _StepBadge(numText: '১', color: cs.primary, onColor: cs.onPrimary),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text('সূচিপত্র আপলোড করুন', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                              ),
                              TextButton(onPressed: _pasteText, child: const Text('পেস্ট করুন')),
                            ],
                          ),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _pickFile,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: cs.outlineVariant, width: 1.5),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: cs.primaryContainer,
                                    foregroundColor: cs.onPrimaryContainer,
                                    child: const Icon(Icons.upload_file_rounded),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          plan.bookTitle.isNotEmpty
                                              ? plan.bookTitle
                                              : (_pickedFileName ?? 'ফাইল বা ছবি নির্বাচন করুন'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          'TXT, CSV, MD, PDF, PNG/JPG',
                                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded),
                                ],
                              ),
                            ),
                          ),
                          if (_imagePreview != null) ...[
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(_imagePreview!, height: 150, fit: BoxFit.cover),
                            ),
                          ],
                          if (plan.chapters.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Chip(
                                        visualDensity: VisualDensity.compact,
                                        backgroundColor: cs.primaryContainer,
                                        side: BorderSide.none,
                                        label: Text('${schedule.category.icon} ${schedule.category.label}', style: TextStyle(fontSize: 12, color: cs.onPrimaryContainer, fontWeight: FontWeight.w600)),
                                      ),
                                      const SizedBox(width: 6),
                                      Text('${plan.chapters.length} অধ্যায় · ${schedule.totalPages} পৃ.', style: tt.bodySmall),
                                    ],
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      DropdownButton<String>(
                                        value: plan.categoryOverride,
                                        isDense: true,
                                        underline: const SizedBox.shrink(),
                                        style: tt.bodySmall?.copyWith(color: cs.onSurface),
                                        items: [
                                          const DropdownMenuItem(value: 'auto', child: Text('অটো')),
                                          ...StudyCategory.values.map(
                                            (c) => DropdownMenuItem(value: c.id, child: Text(c.label)),
                                          ),
                                        ],
                                        onChanged: (v) {
                                          if (v == null) return;
                                          setState(() => plan.categoryOverride = v);
                                          widget.onPlanChanged();
                                        },
                                      ),
                                      TextButton(
                                        onPressed: () => showChapterEditorSheet(
                                          context,
                                          plan: plan,
                                          onChanged: () {
                                            setState(() {});
                                            widget.onPlanChanged();
                                          },
                                        ),
                                        child: const Text('এডিট'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('উদাহরণ:', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              ActionChip(label: const Text('ইতিহাস'), visualDensity: VisualDensity.compact, onPressed: () => _loadSample('history')),
                              ActionChip(label: const Text('ভূগোল'), visualDensity: VisualDensity.compact, onPressed: () => _loadSample('geography')),
                              ActionChip(label: const Text('পদার্থবিজ্ঞান'), visualDensity: VisualDensity.compact, onPressed: () => _loadSample('science')),
                            ],
                          ),

                          const Divider(height: 28),

                          // OPTION 2: Hours per day
                          Row(
                            children: [
                              _StepBadge(numText: '২', color: cs.primary, onColor: cs.onPrimary),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text('প্রতিদিন কত ঘণ্টা পড়বেন?', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                              ),
                              Text('${plan.hoursPerDay} ঘ.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: cs.primary)),
                            ],
                          ),
                          Slider(
                            value: plan.hoursPerDay.clamp(0.5, 10.0),
                            min: 0.5,
                            max: 10.0,
                            divisions: 19,
                            label: '${plan.hoursPerDay} ঘ.',
                            onChanged: (v) {
                              setState(() => plan.hoursPerDay = v);
                              widget.onPlanChanged();
                            },
                          ),
                          Wrap(
                            spacing: 8,
                            children: [1.0, 2.0, 3.0, 4.0].map((hr) {
                              final selected = plan.hoursPerDay == hr;
                              return ChoiceChip(
                                label: Text('${hr.toInt()}h'),
                                visualDensity: VisualDensity.compact,
                                selected: selected,
                                onSelected: (_) {
                                  setState(() => plan.hoursPerDay = hr);
                                  widget.onPlanChanged();
                                },
                              );
                            }).toList(),
                          ),

                          const Divider(height: 28),

                          // OPTION 3: Total Days
                          Row(
                            children: [
                              _StepBadge(numText: '৩', color: cs.primary, onColor: cs.onPrimary),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text('কত দিনে শেষ করবেন?', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                              ),
                              Text('${plan.targetDays} দিন', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: cs.primary)),
                            ],
                          ),
                          Slider(
                            value: plan.targetDays.clamp(3, 90).toDouble(),
                            min: 3,
                            max: 90,
                            divisions: 87,
                            label: '${plan.targetDays} দিন',
                            onChanged: (v) {
                              setState(() => plan.targetDays = v.round());
                              widget.onPlanChanged();
                            },
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text('প্রায়োরিটি:', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SegmentedButton<StudyPriority>(
                                  showSelectedIcon: false,
                                  style: ButtonStyle(
                                    visualDensity: VisualDensity.compact,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  segments: const [
                                    ButtonSegment(value: StudyPriority.high, label: Text('উচ্চ')),
                                    ButtonSegment(value: StudyPriority.medium, label: Text('মাঝারি')),
                                    ButtonSegment(value: StudyPriority.low, label: Text('কম')),
                                  ],
                                  selected: {plan.priority},
                                  onSelectionChanged: (s) {
                                    setState(() => plan.priority = s.first);
                                    widget.onPlanChanged();
                                  },
                                ),
                              ),
                            ],
                          ),

                          if (schedule.totalPages > 0) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: schedule.isTight
                                    ? Colors.amber.withValues(alpha: 0.14)
                                    : cs.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: schedule.isTight ? Colors.amber.shade700 : cs.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      schedule.isTight
                                          ? 'গড়ে ~${schedule.avgPagesPerDay.ceil()} পৃ./দিন (${formatDurationBn(schedule.avgMinutesPerDay.round())}) লাগবে।'
                                          : 'গড়ে ~${schedule.avgPagesPerDay.round().clamp(1, 999)} পৃ./দিন · শেষ হবে ${formatDateBn(schedule.endDate)}',
                                      style: tt.bodySmall,
                                    ),
                                  ),
                                  if (schedule.isTight)
                                    TextButton(
                                      onPressed: () {
                                        setState(() => plan.targetDays = schedule.suggestedDays);
                                        widget.onPlanChanged();
                                      },
                                      child: Text('${schedule.suggestedDays} দিন'),
                                    ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: () {
                              if (plan.chapters.isEmpty) {
                                _toast('প্রথমে সূচিপত্র আপলোড বা একটি উদাহরণ সিলেক্ট করুন');
                                return;
                              }
                              widget.onOpenTimeline();
                            },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded),
                            label: const Text('রুটিন তৈরি করুন / Generate Routine', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({required this.numText, required this.color, required this.onColor});
  final String numText;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(numText, style: TextStyle(color: onColor, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}

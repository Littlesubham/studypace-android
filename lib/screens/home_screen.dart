import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../logic/ai_service.dart';
import '../logic/syllabus_parser.dart';
import '../models/study_models.dart';
import '../widgets/dialogs.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.plan,
    required this.savedPlans,
    required this.lang,
    required this.isDark,
    required this.apiKey,
    required this.startTime,
    required this.onToggleLang,
    required this.onToggleTheme,
    required this.onSaveSettings,
    required this.onPlanChanged,
    required this.onOpenTimeline,
    required this.onLoadSaved,
    required this.onDeleteSaved,
  });

  final StudyPlan plan;
  final List<StudyPlan> savedPlans;
  final String lang;
  final bool isDark;
  final String apiKey;
  final TimeOfDay startTime;
  final VoidCallback onToggleLang;
  final VoidCallback onToggleTheme;
  final void Function(String key, TimeOfDay time) onSaveSettings;
  final VoidCallback onPlanChanged;
  final VoidCallback onOpenTimeline;
  final ValueChanged<StudyPlan> onLoadSaved;
  final ValueChanged<String> onDeleteSaved;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _analyzing = false;
  bool _needsKey = false;
  String? _fileName;

  StudyPlan get plan => widget.plan;
  bool get isBn => widget.lang == 'bn';

  Future<void> _pickFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'pdf', 'txt', 'md', 'csv', 'json'],
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final ext = (file.extension ?? '').toLowerCase();
      final baseTitle = file.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' ').trim();
      final isImg = ['png', 'jpg', 'jpeg', 'webp'].contains(ext);
      final isPdf = ext == 'pdf';

      setState(() {
        _fileName = file.name;
        _needsKey = false;
      });

      if (isImg || isPdf) {
        if (isPdf) {
          final txt = extractPrintablePdfText(bytes);
          final localParsed = parseSyllabusText(txt);
          if (localParsed.isNotEmpty) {
            setState(() {
              plan.bookTitle = baseTitle;
              plan.chapters = localParsed;
              plan.aiUsed = false;
              plan.categoryOverride = 'auto';
              plan.completedKeys.clear();
            });
            widget.onPlanChanged();
            _toast(isBn ? '✓ ${localParsed.length}টি অধ্যায় পাওয়া গেছে' : '✓ ${localParsed.length} chapters detected');
            return;
          }
        }

        // AI Vision API detection for photos and scanned PDFs
        setState(() => _analyzing = true);
        final mime = isPdf ? 'application/pdf' : (ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg');
        try {
          final res = await detectChaptersWithGemini(bytes: bytes, mimeType: mime, userApiKey: widget.apiKey);
          if (res.chapters.isNotEmpty) {
            setState(() {
              plan.bookTitle = res.bookTitle.isNotEmpty ? res.bookTitle : baseTitle;
              plan.categoryOverride = res.category.id;
              plan.chapters = res.chapters;
              plan.aiUsed = true;
              plan.completedKeys.clear();
            });
            widget.onPlanChanged();
            _toast(isBn ? '✓ AI ${res.chapters.length}টি অধ্যায় শনাক্ত করেছে' : '✓ AI detected ${res.chapters.length} chapters');
          } else {
            _toast(isBn ? 'অধ্যায় পাওয়া যায়নি' : 'No chapters found in image.');
          }
        } on MissingApiKeyException {
          setState(() => _needsKey = true);
          if (mounted) {
            _toast(isBn ? 'AI ছবি পড়তে Settings-এ Gemini API Key দিন' : 'Add Gemini API key in Settings to scan photos.');
          }
        } catch (e) {
          if (mounted) {
            showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(isBn ? 'AI ছবি পড়তে পারেনি' : 'AI Scan Error'),
                content: SelectableText(e.toString()),
                actions: [
                  TextButton(
                    onPressed: () { Navigator.of(ctx).pop(); _openSettings(); },
                    child: Text(isBn ? 'Key চেক করুন' : 'Check Key'),
                  ),
                  FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
                ],
              ),
            );
          }
        } finally {
          if (mounted) setState(() => _analyzing = false);
        }
        return;
      }

      final text = utf8.decode(bytes, allowMalformed: true);
      if (ext == 'json') {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) {
          final loaded = StudyPlan.fromJson(decoded);
          setState(() {
            plan.bookTitle = loaded.bookTitle.isEmpty ? baseTitle : loaded.bookTitle;
            plan.chapters = loaded.chapters;
            plan.hoursPerDay = loaded.hoursPerDay;
            plan.targetDays = loaded.targetDays;
            plan.priority = loaded.priority;
            plan.aiUsed = false;
            plan.completedKeys.clear();
          });
          widget.onPlanChanged();
          _toast(isBn ? '✓ প্ল্যান লোড হয়েছে' : '✓ Plan loaded');
          return;
        }
      }

      final parsed = parseSyllabusText(text);
      if (parsed.isNotEmpty) {
        setState(() {
          plan.bookTitle = baseTitle;
          plan.categoryOverride = 'auto';
          plan.chapters = parsed;
          plan.aiUsed = false;
          plan.completedKeys.clear();
        });
        widget.onPlanChanged();
        _toast(isBn ? '✓ ${parsed.length}টি অধ্যায় পাওয়া গেছে' : '✓ ${parsed.length} chapters detected');
      } else {
        _toast(isBn ? 'পৃষ্ঠা নম্বর পাওয়া যায়নি' : 'No page numbers detected.');
      }
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  Future<void> _openPaste() async {
    final parsed = await showPasteTocSheet(context, widget.lang);
    if (parsed == null || parsed.isEmpty) return;
    setState(() {
      _needsKey = false;
      plan.chapters = parsed;
      plan.aiUsed = false;
      plan.categoryOverride = 'auto';
      if (plan.bookTitle.isEmpty) plan.bookTitle = parsed.first.title;
      plan.completedKeys.clear();
    });
    widget.onPlanChanged();
  }

  void _clearUpload() {
    setState(() {
      _fileName = null;
      _needsKey = false;
      plan.bookTitle = '';
      plan.chapters = [];
      plan.categoryOverride = 'auto';
      plan.aiUsed = false;
      plan.completedKeys.clear();
    });
    widget.onPlanChanged();
    _toast(isBn ? 'ফাইল সরানো হয়েছে' : 'Removed — ready to upload another');
  }

  void _openSettings() {
    showSettingsDialog(
      context,
      lang: widget.lang,
      apiKey: widget.apiKey,
      startTime: widget.startTime,
      onSave: widget.onSaveSettings,
    );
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
    final totalPages = plan.chapters.fold<int>(0, (s, c) => s + c.pages);

    return Scaffold(
      appBar: AppBar(
        title: const Text('StudyPace', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          TextButton(
            onPressed: widget.onToggleLang,
            child: Text(isBn ? 'EN' : 'বাংলা', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          IconButton(
            tooltip: isBn ? 'থিম বদলান' : 'Toggle theme',
            icon: Icon(widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: widget.onToggleTheme,
          ),
          IconButton(
            tooltip: isBn ? 'সেটিংস' : 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
          Badge(
            isLabelVisible: widget.savedPlans.isNotEmpty,
            label: Text('${widget.savedPlans.length}'),
            child: IconButton(
              tooltip: isBn ? 'সেভ করা প্ল্যান' : 'Saved plans',
              icon: const Icon(Icons.bookmarks_outlined),
              onPressed: () => showSavedPlansSheet(
                context,
                lang: widget.lang,
                saved: widget.savedPlans,
                onLoad: widget.onLoadSaved,
                onDelete: widget.onDeleteSaved,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isBn ? 'সহজ স্টাডি রুটিন' : 'Simple Study Routine',
                    textAlign: TextAlign.center,
                    style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isBn
                        ? 'সূচিপত্র আপলোড করুন, সময় ও দিন দিন — রুটিন তৈরি হবে।'
                        : 'Upload a Table of Contents, pick hours & days.',
                    textAlign: TextAlign.center,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),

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
                          // 1. Upload TOC (minimal status pill only — no full data dump!)
                          Row(
                            children: [
                              _BadgeNum('1', cs.primary, cs.onPrimary),
                              const SizedBox(width: 8),
                              Expanded(child: Text(isBn ? 'সূচিপত্র আপলোড করুন' : 'Upload Table of Contents', style: const TextStyle(fontWeight: FontWeight.w600))),
                              TextButton(onPressed: _openPaste, child: Text(isBn ? 'পেস্ট' : 'Paste')),
                            ],
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: _analyzing ? null : _pickFile,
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
                                    child: _analyzing
                                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                        : const Icon(Icons.upload_file_rounded),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _analyzing
                                              ? (isBn ? 'AI দিয়ে ছবি পড়া হচ্ছে...' : 'Reading photo with AI...')
                                              : (_fileName ?? (isBn ? 'ছবি, PDF বা টেক্সট ফাইল' : 'Photo, PDF, or text file')),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          isBn ? 'AI ছবি থেকে অধ্যায় শনাক্ত করে' : 'AI detects chapters & pages from photos',
                                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (plan.chapters.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(10)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      isBn
                                          ? '✓ ${plan.chapters.length}টি অধ্যায় · $totalPages পৃ.${plan.aiUsed ? ' (AI)' : ''}'
                                          : '✓ ${plan.chapters.length} chapters · $totalPages pgs${plan.aiUsed ? ' (AI)' : ''}',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onPrimaryContainer),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: isBn ? 'অন্য ছবি আপলোড' : 'Re-upload',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(Icons.refresh_rounded, size: 18, color: cs.onPrimaryContainer),
                                    onPressed: _analyzing ? null : _pickFile,
                                  ),
                                  IconButton(
                                    tooltip: isBn ? 'এডিট' : 'Edit',
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(Icons.edit_outlined, size: 18, color: cs.onPrimaryContainer),
                                    onPressed: () => showChapterEditorSheet(context, lang: widget.lang, plan: plan, onChanged: () { setState(() {}); widget.onPlanChanged(); }),
                                  ),
                                  IconButton(
                                    tooltip: isBn ? 'সরান' : 'Remove',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close_rounded, size: 18, color: Colors.redAccent),
                                    onPressed: _clearUpload,
                                  ),
                                ],
                              ),
                            ),
                          ] else if (_needsKey || _fileName != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.amber.shade700),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _needsKey
                                          ? (isBn ? 'AI ছবির জন্য API Key দিন' : 'Add Gemini API key for AI scan')
                                          : (_fileName ?? ''),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  if (_needsKey)
                                    TextButton(onPressed: _openSettings, child: Text(isBn ? 'Key' : 'Key')),
                                  IconButton(
                                    tooltip: isBn ? 'অন্য ছবি আপলোড' : 'Re-upload',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    onPressed: _analyzing ? null : _pickFile,
                                  ),
                                  IconButton(
                                    tooltip: isBn ? 'সরান' : 'Remove',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close_rounded, size: 18, color: Colors.redAccent),
                                    onPressed: _clearUpload,
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const Divider(height: 28),

                          // 2. Hours per day
                          Row(
                            children: [
                              _BadgeNum('2', cs.primary, cs.onPrimary),
                              const SizedBox(width: 8),
                              Expanded(child: Text(isBn ? 'প্রতিদিন কত ঘণ্টা পড়বেন' : 'Hours per day', style: const TextStyle(fontWeight: FontWeight.w600))),
                              Text('${plan.hoursPerDay}${isBn ? ' ঘ.' : 'h'}', style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
                            ],
                          ),
                          Slider(
                            value: plan.hoursPerDay.clamp(0.5, 10.0),
                            min: 0.5, max: 10.0, divisions: 19,
                            onChanged: (v) { setState(() => plan.hoursPerDay = v); widget.onPlanChanged(); },
                          ),
                          Wrap(
                            spacing: 6,
                            children: [1.0, 2.0, 3.0, 4.0].map((hr) => ChoiceChip(
                              label: Text('${hr.toInt()}h'),
                              visualDensity: VisualDensity.compact,
                              selected: plan.hoursPerDay == hr,
                              onSelected: (_) { setState(() => plan.hoursPerDay = hr); widget.onPlanChanged(); },
                            )).toList(),
                          ),

                          const Divider(height: 28),

                          // 3. Days to complete
                          Row(
                            children: [
                              _BadgeNum('3', cs.primary, cs.onPrimary),
                              const SizedBox(width: 8),
                              Expanded(child: Text(isBn ? 'কত দিনে শেষ করবেন' : 'Days to complete', style: const TextStyle(fontWeight: FontWeight.w600))),
                              Text('${plan.targetDays} ${isBn ? 'দিন' : 'days'}', style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
                            ],
                          ),
                          Slider(
                            value: plan.targetDays.clamp(3, 90).toDouble(),
                            min: 3, max: 90, divisions: 87,
                            onChanged: (v) { setState(() => plan.targetDays = v.round()); widget.onPlanChanged(); },
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(isBn ? 'প্রায়োরিটি' : 'Priority', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SegmentedButton<StudyPriority>(
                                  showSelectedIcon: false,
                                  style: const ButtonStyle(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                                  segments: [
                                    ButtonSegment(value: StudyPriority.high, label: Text(isBn ? 'উচ্চ' : 'High')),
                                    ButtonSegment(value: StudyPriority.medium, label: Text(isBn ? 'মাঝারি' : 'Med')),
                                    ButtonSegment(value: StudyPriority.low, label: Text(isBn ? 'কম' : 'Low')),
                                  ],
                                  selected: {plan.priority},
                                  onSelectionChanged: (s) { setState(() => plan.priority = s.first); widget.onPlanChanged(); },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: () {
                              if (plan.chapters.isEmpty) {
                                _toast(isBn ? 'প্রথমে সূচিপত্র আপলোড বা পেস্ট করুন' : 'Upload or paste a Table of Contents first.');
                                return;
                              }
                              widget.onOpenTimeline();
                            },
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            child: Text(isBn ? 'রুটিন তৈরি করুন →' : 'Generate Routine →', style: const TextStyle(fontWeight: FontWeight.w600)),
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

class _BadgeNum extends StatelessWidget {
  const _BadgeNum(this.text, this.bg, this.fg);
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24, height: 24, alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}

import 'dart:convert';

enum StudyPriority {
  high('high', 'High', 'উচ্চ', 1.15),
  medium('medium', 'Medium', 'মাঝারি', 1.0),
  low('low', 'Low', 'কম', 0.9);

  const StudyPriority(this.id, this.labelEn, this.labelBn, this.factor);
  final String id;
  final String labelEn;
  final String labelBn;
  final double factor;

  String label(String lang) => lang == 'bn' ? labelBn : labelEn;

  static StudyPriority fromId(String? id) => StudyPriority.values.firstWhere(
        (p) => p.id == id,
        orElse: () => StudyPriority.medium,
      );
}

enum StudyCategory {
  history('history', 'History', 'ইতিহাস', '🏛️', 2.8, [
    'history', 'ইতিহাস', 'mughal', 'মুঘল', 'empire', 'revolt', '১৮৫৭', '1857',
    'british', 'স্বাধীনতা', 'আন্দোলন', 'dynasty', 'gandhi', 'গান্ধী',
  ]),
  geography('geography', 'Geography', 'ভূগোল', '🌍', 3.0, [
    'geography', 'ভূগোল', 'climate', 'জলবায়ু', 'monsoon', 'মৌসুমি', 'river',
    'নদী', 'mountain', 'পর্বত', 'soil', 'মাটি', 'map', 'ocean',
  ]),
  science('science', 'Science', 'বিজ্ঞান', '🔬', 3.8, [
    'physics', 'chemistry', 'biology', 'science', 'পদার্থ', 'রসায়ন', 'জীববিজ্ঞান',
    'vector', 'ভেক্টর', 'force', 'বলবিদ্যা', 'motion', 'গতি', 'atom', 'cell',
  ]),
  math('math', 'Math', 'গণিত', '📐', 4.8, [
    'math', 'গণিত', 'algebra', 'বীজগণিত', 'calculus', 'geometry', 'জ্যামিতি',
    'matrix', 'integral', 'derivative', 'theorem',
  ]),
  cs('cs', 'Computer / CS', 'কম্পিউটার', '💻', 4.2, [
    'algorithm', 'data structure', 'python', 'javascript', 'database', 'sql',
    'network', 'graph', 'tree', 'recursion', 'computer', 'কম্পিউটার',
  ]),
  literature('literature', 'Literature', 'সাহিত্য', '📖', 2.3, [
    'literature', 'সাহিত্য', 'poetry', 'কবিতা', 'novel', 'উপন্যাস', 'grammar', 'ব্যাকরণ',
  ]),
  polity('polity', 'Polity & Econ', 'পলিটি ও অর্থনীতি', '⚖️', 3.1, [
    'polity', 'constitution', 'সংবিধান', 'economics', 'অর্থনীতি', 'gdp', 'budget', 'বাজেট',
  ]),
  general('general', 'General', 'সাধারণ', '📚', 3.0, []);

  const StudyCategory(this.id, this.labelEn, this.labelBn, this.icon, this.minPerPage, this.keywords);
  final String id;
  final String labelEn;
  final String labelBn;
  final String icon;
  final double minPerPage;
  final List<String> keywords;

  String label(String lang) => lang == 'bn' ? labelBn : labelEn;

  static StudyCategory fromId(String? id) => StudyCategory.values.firstWhere(
        (c) => c.id == id,
        orElse: () => StudyCategory.general,
      );
}

class Chapter {
  Chapter({required this.id, required this.title, required this.startPage, required this.endPage});

  final String id;
  String title;
  int startPage;
  int endPage;

  int get pages => (endPage - startPage + 1).clamp(1, 5000);

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'startPage': startPage, 'endPage': endPage};

  factory Chapter.fromJson(Map<String, dynamic> json, [int fallbackIdx = 0]) {
    final sp = ((json['startPage'] as num?)?.round() ?? 1).clamp(1, 5000);
    final ep = ((json['endPage'] as num?)?.round() ?? sp).clamp(sp, 5000);
    return Chapter(
      id: (json['id'] as String?) ?? 'ch_$fallbackIdx',
      title: (json['title'] as String?)?.trim() ?? 'Chapter ${fallbackIdx + 1}',
      startPage: sp,
      endPage: ep,
    );
  }
}

class StudyPlan {
  StudyPlan({
    required this.id,
    required this.bookTitle,
    required this.chapters,
    this.categoryOverride = 'auto',
    this.hoursPerDay = 2.0,
    this.targetDays = 21,
    this.priority = StudyPriority.medium,
    this.aiUsed = false,
    DateTime? startDate,
    Set<String>? completedKeys,
    DateTime? savedAt,
  })  : startDate = startDate ?? DateTime.now(),
        completedKeys = completedKeys ?? <String>{},
        savedAt = savedAt ?? DateTime.now();

  String id;
  String bookTitle;
  String categoryOverride;
  List<Chapter> chapters;
  double hoursPerDay;
  int targetDays;
  StudyPriority priority;
  bool aiUsed;
  DateTime startDate;
  Set<String> completedKeys;
  DateTime savedAt;

  StudyPlan copy() => StudyPlan(
        id: id,
        bookTitle: bookTitle,
        categoryOverride: categoryOverride,
        chapters: chapters.map((c) => Chapter(id: c.id, title: c.title, startPage: c.startPage, endPage: c.endPage)).toList(),
        hoursPerDay: hoursPerDay,
        targetDays: targetDays,
        priority: priority,
        aiUsed: aiUsed,
        startDate: startDate,
        completedKeys: Set<String>.from(completedKeys),
        savedAt: savedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookTitle': bookTitle,
        'categoryOverride': categoryOverride,
        'chapters': chapters.map((c) => c.toJson()).toList(),
        'hoursPerDay': hoursPerDay,
        'targetDays': targetDays,
        'priority': priority.id,
        'aiUsed': aiUsed,
        'startDate': startDate.toIso8601String(),
        'completedKeys': completedKeys.toList(),
        'savedAt': savedAt.toIso8601String(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory StudyPlan.fromJson(Map<String, dynamic> json) {
    final raw = (json['chapters'] as List<dynamic>?) ?? const [];
    final chapters = <Chapter>[];
    for (var i = 0; i < raw.length; i++) {
      if (raw[i] is Map<String, dynamic>) chapters.add(Chapter.fromJson(raw[i] as Map<String, dynamic>, i));
    }
    return StudyPlan(
      id: (json['id'] as String?) ?? 'plan_${DateTime.now().millisecondsSinceEpoch}',
      bookTitle: (json['bookTitle'] as String?) ?? '',
      categoryOverride: (json['categoryOverride'] as String?) ?? 'auto',
      chapters: chapters,
      hoursPerDay: ((json['hoursPerDay'] as num?)?.toDouble() ?? 2.0).clamp(0.5, 16.0),
      targetDays: ((json['targetDays'] as num?)?.round() ?? 21).clamp(1, 365),
      priority: StudyPriority.fromId(json['priority'] as String?),
      aiUsed: json['aiUsed'] == true,
      startDate: DateTime.tryParse((json['startDate'] as String?) ?? '') ?? DateTime.now(),
      completedKeys: ((json['completedKeys'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toSet(),
      savedAt: DateTime.tryParse((json['savedAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}

class TimeBlock {
  TimeBlock({required this.isBreak, required this.minutes, this.start = '', this.end = ''});
  final bool isBreak;
  final int minutes;
  final String start;
  final String end;
}

class DayTask {
  DayTask({
    required this.chapterId,
    required this.chapterTitle,
    required this.startPage,
    required this.endPage,
    required this.pages,
    required this.minutes,
    required this.taskKey,
    this.partNum,
    this.partTotal,
  });

  final String chapterId;
  final String chapterTitle;
  final int startPage;
  final int endPage;
  final int pages;
  final int minutes;
  final String taskKey;
  int? partNum;
  int? partTotal;
}

class DaySchedule {
  DaySchedule({required this.dayNum, required this.date, required this.tasks, required this.sessions});
  final int dayNum;
  final DateTime date;
  final List<DayTask> tasks;
  final List<TimeBlock> sessions;

  int get pages => tasks.fold(0, (s, t) => s + t.pages);
  int get minutes => tasks.fold(0, (s, t) => s + t.minutes);
}

class BuiltSchedule {
  BuiltSchedule({
    required this.category,
    required this.priority,
    required this.totalPages,
    required this.days,
  });

  final StudyCategory category;
  final StudyPriority priority;
  final int totalPages;
  final List<DaySchedule> days;
}

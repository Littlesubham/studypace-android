import 'dart:convert';

enum StudyPriority {
  high('high', 'উচ্চ / High', 1.15),
  medium('medium', 'মাঝারি / Medium', 1.0),
  low('low', 'কম / Low', 0.9);

  const StudyPriority(this.id, this.label, this.factor);
  final String id;
  final String label;
  final double factor;

  static StudyPriority fromId(String? id) => StudyPriority.values.firstWhere(
        (p) => p.id == id,
        orElse: () => StudyPriority.medium,
      );
}

enum StudyCategory {
  history(
    'history',
    'ইতিহাস / History',
    '🏛️',
    2.8,
    [
      'history', 'ইতিহাস', 'mughal', 'মুঘল', 'empire', 'revolt', '১৮৫৭', '1857',
      'colonial', 'british', 'স্বাধীনতা', 'আন্দোলন', 'dynasty', 'যুগ', 'medieval',
      'ancient', 'প্রাচীন', 'আধুনিক', 'modern', 'world war', 'revolution',
      'গুপ্ত', 'মৌর্য', 'সুলতানি', 'gandhi', 'গান্ধী', 'national movement',
    ],
  ),
  geography(
    'geography',
    'ভূগোল / Geography',
    '🌍',
    3.0,
    [
      'geography', 'ভূগোল', 'climate', 'জলবায়ু', 'monsoon', 'মৌসুমি', 'river',
      'নদী', 'mountain', 'পর্বত', 'soil', 'মাটি', 'মৃত্তিকা', 'forest', 'অরণ্য',
      'map', 'মানচিত্র', 'latitude', 'longitude', 'continent', 'ocean', 'মহাসাগর',
      'atmosphere', 'বায়ুমণ্ডল', 'earthquake', 'ভূমিকম্প', 'resources', 'সম্পদ',
    ],
  ),
  science(
    'science',
    'বিজ্ঞান / Science',
    '🔬',
    3.8,
    [
      'physics', 'chemistry', 'biology', 'science', 'পদার্থ', 'রসায়ন', 'জীববিজ্ঞান',
      'বিজ্ঞান', 'vector', 'ভেক্টর', 'force', 'বলবিদ্যা', 'motion', 'গতি',
      'thermodynamic', 'তাপ', 'quantum', 'atom', 'পরমাণু', 'organic', 'জৈব',
      'cell', 'কোষ', 'genetics', 'acid', 'electricity', 'তড়িৎ', 'wave', 'তরঙ্গ',
      'optics', 'আলো', 'gravitation', 'মহাকর্ষ',
    ],
  ),
  math(
    'math',
    'গণিত / Math',
    '📐',
    4.8,
    [
      'math', 'mathematics', 'গণিত', 'algebra', 'বীজগণিত', 'calculus', 'ক্যালকুলাস',
      'geometry', 'জ্যামিতি', 'trigonometry', 'ত্রিকোণমিতি', 'matrix', 'ম্যাট্রিক্স',
      'integral', 'derivative', 'probability', 'সম্ভাব্যতা', 'statistics',
      'পরিসংখ্যান', 'equation', 'সমীকরণ', 'theorem', 'উপপাদ্য',
    ],
  ),
  cs(
    'cs',
    'কম্পিউটার / CS',
    '💻',
    4.2,
    [
      'algorithm', 'data structure', 'programming', 'python', 'java', 'javascript',
      'database', 'sql', 'network', 'operating system', 'graph', 'tree',
      'recursion', 'dynamic programming', 'big-o', 'compiler', 'computer',
      'কম্পিউটার', 'সফটওয়্যার', 'ডাটা',
    ],
  ),
  literature(
    'literature',
    'সাহিত্য / Lit',
    '📖',
    2.3,
    [
      'literature', 'সাহিত্য', 'poetry', 'কবিতা', 'novel', 'উপন্যাস', 'story',
      'গল্প', 'drama', 'নাটক', 'grammar', 'ব্যাকরণ', 'essay', 'প্রবন্ধ', 'রচনা',
      'বাংলা', 'english', 'prose', 'poem', 'rhetoric',
    ],
  ),
  polity(
    'polity',
    'পলিটি ও অর্থনীতি',
    '⚖️',
    3.1,
    [
      'polity', 'constitution', 'সংবিধান', 'parliament', 'সংসদ', 'judiciary',
      'economics', 'অর্থনীতি', 'gdp', 'inflation', 'মুদ্রাস্ফীতি', 'budget', 'বাজেট',
      'market', 'বাজার', 'civics', 'পৌরনীতি', 'governance', 'rights', 'অধিকার',
    ],
  ),
  general('general', 'সাধারণ / General', '📚', 3.0, []);

  const StudyCategory(this.id, this.label, this.icon, this.minPerPage, this.keywords);
  final String id;
  final String label;
  final String icon;
  final double minPerPage;
  final List<String> keywords;

  static StudyCategory fromId(String? id) => StudyCategory.values.firstWhere(
        (c) => c.id == id,
        orElse: () => StudyCategory.general,
      );
}

class Chapter {
  Chapter({
    required this.id,
    required this.title,
    required this.startPage,
    required this.endPage,
  });

  final String id;
  String title;
  int startPage;
  int endPage;

  int get pages => (endPage - startPage + 1).clamp(1, 5000);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'startPage': startPage,
        'endPage': endPage,
      };

  factory Chapter.fromJson(Map<String, dynamic> json, [int fallbackIdx = 0]) {
    final sp = ((json['startPage'] as num?)?.round() ?? 1).clamp(1, 5000);
    final ep = ((json['endPage'] as num?)?.round() ?? sp).clamp(sp, 5000);
    return Chapter(
      id: (json['id'] as String?) ?? 'ch_$fallbackIdx',
      title: (json['title'] as String?)?.trim() ?? 'অধ্যায় ${fallbackIdx + 1}',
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
  DateTime startDate;
  Set<String> completedKeys;
  DateTime savedAt;

  StudyPlan copy() => StudyPlan(
        id: id,
        bookTitle: bookTitle,
        categoryOverride: categoryOverride,
        chapters: chapters
            .map((c) => Chapter(id: c.id, title: c.title, startPage: c.startPage, endPage: c.endPage))
            .toList(),
        hoursPerDay: hoursPerDay,
        targetDays: targetDays,
        priority: priority,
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
        'startDate': startDate.toIso8601String(),
        'completedKeys': completedKeys.toList(),
        'savedAt': savedAt.toIso8601String(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory StudyPlan.fromJson(Map<String, dynamic> json) {
    final rawChapters = (json['chapters'] as List<dynamic>?) ?? const [];
    final chapters = <Chapter>[];
    for (var i = 0; i < rawChapters.length; i++) {
      final item = rawChapters[i];
      if (item is Map<String, dynamic>) {
        chapters.add(Chapter.fromJson(item, i));
      }
    }
    return StudyPlan(
      id: (json['id'] as String?) ?? 'plan_${DateTime.now().millisecondsSinceEpoch}',
      bookTitle: (json['bookTitle'] as String?) ?? '',
      categoryOverride: (json['categoryOverride'] as String?) ?? 'auto',
      chapters: chapters,
      hoursPerDay: ((json['hoursPerDay'] as num?)?.toDouble() ?? 2.0).clamp(0.5, 16.0),
      targetDays: ((json['targetDays'] as num?)?.round() ?? 21).clamp(1, 365),
      priority: StudyPriority.fromId(json['priority'] as String?),
      startDate: DateTime.tryParse((json['startDate'] as String?) ?? '') ?? DateTime.now(),
      completedKeys: ((json['completedKeys'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toSet(),
      savedAt: DateTime.tryParse((json['savedAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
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
    this.partLabel,
  });

  final String chapterId;
  final String chapterTitle;
  final int startPage;
  final int endPage;
  final int pages;
  final int minutes;
  final String taskKey;
  String? partLabel;
}

class DaySchedule {
  DaySchedule({
    required this.dayNum,
    required this.date,
    required this.tasks,
  });

  final int dayNum;
  final DateTime date;
  final List<DayTask> tasks;

  int get pages => tasks.fold(0, (s, t) => s + t.pages);
  int get minutes => tasks.fold(0, (s, t) => s + t.minutes);
}

class BuiltSchedule {
  BuiltSchedule({
    required this.category,
    required this.priority,
    required this.totalPages,
    required this.totalMinutesNeeded,
    required this.avgPagesPerDay,
    required this.avgMinutesPerDay,
    required this.suggestedDays,
    required this.isTight,
    required this.endDate,
    required this.days,
  });

  final StudyCategory category;
  final StudyPriority priority;
  final int totalPages;
  final int totalMinutesNeeded;
  final double avgPagesPerDay;
  final double avgMinutesPerDay;
  final int suggestedDays;
  final bool isTight;
  final DateTime endDate;
  final List<DaySchedule> days;
}

StudyPlan createSamplePlan(String key) {
  final now = DateTime.now();
  final id = 'plan_${now.millisecondsSinceEpoch}';
  switch (key) {
    case 'history':
      return StudyPlan(
        id: id,
        bookTitle: 'আধুনিক ভারতের ইতিহাস (Modern Indian History)',
        hoursPerDay: 2.0,
        targetDays: 20,
        priority: StudyPriority.high,
        chapters: [
          Chapter(id: 'h1', title: 'অধ্যায় ১: মুঘল সাম্রাজ্যের পতন ও ইউরোপীয়দের আগমন', startPage: 1, endPage: 36),
          Chapter(id: 'h2', title: 'অধ্যায় ২: বাংলা ও ভারতে ব্রিটিশ বিস্তার', startPage: 37, endPage: 82),
          Chapter(id: 'h3', title: 'অধ্যায় ৩: ১৮৫৭ সালের মহাবিদ্রোহ', startPage: 83, endPage: 120),
          Chapter(id: 'h4', title: 'অধ্যায় ৪: সামাজিক ও ধর্মীয় সংস্কার আন্দোলন', startPage: 121, endPage: 164),
          Chapter(id: 'h5', title: 'অধ্যায় ৫: প্রাথমিক জাতীয় আন্দোলন (১৮৮৫–১৯১৮)', startPage: 165, endPage: 214),
          Chapter(id: 'h6', title: 'অধ্যায় ৬: গান্ধী যুগ ও স্বাধীনতা (১৯১৯–১৯৪৭)', startPage: 215, endPage: 270),
        ],
      );
    case 'geography':
      return StudyPlan(
        id: id,
        bookTitle: 'ভারতের ভূগোল (Indian Geography)',
        hoursPerDay: 1.5,
        targetDays: 18,
        priority: StudyPriority.medium,
        chapters: [
          Chapter(id: 'g1', title: 'Unit 1: ভারতের অবস্থান ও ভূ-প্রকৃতি', startPage: 1, endPage: 44),
          Chapter(id: 'g2', title: 'Unit 2: নদ-নদী ও জলসম্পদ', startPage: 45, endPage: 86),
          Chapter(id: 'g3', title: 'Unit 3: জলবায়ু ও মৌসুমি বায়ু', startPage: 87, endPage: 122),
          Chapter(id: 'g4', title: 'Unit 4: মৃত্তিকা ও স্বাভাবিক উদ্ভিদ', startPage: 123, endPage: 160),
          Chapter(id: 'g5', title: 'Unit 5: কৃষি, খনিজ ও শিল্প সম্পদ', startPage: 161, endPage: 210),
        ],
      );
    default:
      return StudyPlan(
        id: id,
        bookTitle: 'পদার্থবিজ্ঞান ১ম পত্র (Physics Paper 1)',
        hoursPerDay: 2.5,
        targetDays: 28,
        priority: StudyPriority.high,
        chapters: [
          Chapter(id: 's1', title: 'অধ্যায় ১: ভৌত জগৎ ও পরিমাপ', startPage: 1, endPage: 26),
          Chapter(id: 's2', title: 'অধ্যায় ২: ভেক্টর (Vectors)', startPage: 27, endPage: 72),
          Chapter(id: 's3', title: 'অধ্যায় ৩: গতিবিদ্যা (Dynamics)', startPage: 73, endPage: 118),
          Chapter(id: 's4', title: 'অধ্যায় ৪: নিউটনীয় বলবিদ্যা', startPage: 119, endPage: 168),
          Chapter(id: 's5', title: 'অধ্যায় ৫: কাজ, শক্তি ও ক্ষমতা', startPage: 169, endPage: 208),
          Chapter(id: 's6', title: 'অধ্যায় ৬: মহাকর্ষ ও অভিকর্ষ', startPage: 209, endPage: 248),
          Chapter(id: 's7', title: 'অধ্যায় ৭: পর্যায়বৃত্ত গতি ও তরঙ্গ', startPage: 249, endPage: 300),
        ],
      );
  }
}

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import '../models/study_models.dart';

const _bnDigits = {
  '০': '0', '১': '1', '২': '2', '৩': '3', '৪': '4',
  '৫': '5', '৬': '6', '৭': '7', '৮': '8', '৯': '9',
};

const weekdaysBn = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহঃ', 'শুক্র', 'শনি', 'রবি'];
const monthsBn = [
  'জানু', 'ফেব্রু', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
  'জুলাই', 'আগস্ট', 'সেপ্টে', 'অক্টো', 'নভে', 'ডিসে',
];

String bnToEnDigits(String input) {
  final sb = StringBuffer();
  for (final ch in input.split('')) {
    sb.write(_bnDigits[ch] ?? ch);
  }
  return sb.toString();
}

String formatDateBn(DateTime dt) =>
    '${dt.day} ${monthsBn[dt.month - 1]}, ${weekdaysBn[dt.weekday - 1]}';

String formatDurationBn(int minutes) {
  final m = math.max(0, minutes);
  final h = m ~/ 60;
  final r = m % 60;
  if (h == 0) return '$r মি.';
  if (r == 0) return '$h ঘ.';
  return '$h ঘ. $r মি.';
}

String _cleanTitle(String raw) {
  return raw
      .replaceAll(RegExp(r'[.\u00B7•_]{2,}'), ' ')
      .replaceAll(RegExp(r'[\s\-–—:,|(]+$'), '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
}

StudyCategory detectCategory(String title, List<Chapter> chapters) {
  final combined = '$title ${chapters.map((c) => c.title).join(' ')}'.toLowerCase();
  if (combined.trim().isEmpty) return StudyCategory.general;

  var best = StudyCategory.general;
  var bestScore = 0;
  for (final cat in StudyCategory.values) {
    if (cat == StudyCategory.general) continue;
    var score = 0;
    for (final kw in cat.keywords) {
      if (combined.contains(kw)) {
        score += kw.length >= 6 ? 2 : 1;
      }
    }
    if (score > bestScore) {
      bestScore = score;
      best = cat;
    }
  }
  return best;
}

StudyCategory resolveCategory(StudyPlan plan) {
  if (plan.categoryOverride != 'auto') {
    return StudyCategory.fromId(plan.categoryOverride);
  }
  return detectCategory(plan.bookTitle, plan.chapters);
}

List<Chapter> parseSyllabusText(String raw) {
  final normalized = bnToEnDigits(raw);
  final lines = normalized
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  final skipRe = RegExp(
    r'^(table of contents|contents|index|syllabus|সূচিপত্র|বিষয়বস্তু|পাঠ্যসূচি|page\s*no\.?|পৃষ্ঠা\s*নং)[\s:–—-]*$',
    caseSensitive: false,
  );
  final rangeRe = RegExp(
    r'^(.*?)(?:[\s.\-–—:|(]+(?:pp?\.?|pg\.?|page|pages|পৃষ্ঠা|পৃ\.?)?\s*)(\d{1,4})\s*(?:[-–—~]|to|থেকে)\s*(\d{1,4})\s*\)?\.?$',
    caseSensitive: false,
  );
  final singleRe = RegExp(
    r'^(.*?)(?:[\s.·•_\-–—:|(]+(?:p\.?|pg\.?|page|পৃষ্ঠা|পৃ\.?)?\s*)(\d{1,4})\s*\)?$',
    caseSensitive: false,
  );

  final drafts = <_DraftChapter>[];
  for (final line in lines) {
    if (skipRe.hasMatch(line)) continue;

    if (line.contains('|') ||
        (RegExp(r'^[^,]+,\s*\d+\s*(,\s*\d+)?').hasMatch(line) &&
            !RegExp(r'pp?\.\s*\d+', caseSensitive: false).hasMatch(line))) {
      final sep = line.contains('|') ? '|' : ',';
      final parts = line.split(sep).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
      if (parts.length >= 2 && RegExp(r'^\d+$').hasMatch(parts[1])) {
        final s = int.tryParse(parts[1]) ?? 0;
        final e = parts.length >= 3 ? int.tryParse(parts[2]) : null;
        if (s > 0 && s <= 5000 && (e == null || (e >= s && e <= 5000))) {
          drafts.add(_DraftChapter(parts[0], s, e));
          continue;
        }
      }
    }

    final rm = rangeRe.firstMatch(line);
    if (rm != null && rm.group(1)!.trim().length >= 2) {
      final s = int.parse(rm.group(2)!);
      final e = int.parse(rm.group(3)!);
      if (s > 0 && e >= s && e <= 5000) {
        drafts.add(_DraftChapter(_cleanTitle(rm.group(1)!), s, e));
        continue;
      }
    }

    final sm = singleRe.firstMatch(line);
    if (sm != null && sm.group(1)!.trim().length >= 2) {
      final s = int.parse(sm.group(2)!);
      if (s > 0 && s <= 5000) {
        drafts.add(_DraftChapter(_cleanTitle(sm.group(1)!), s, null));
      }
    }
  }

  for (var i = 0; i < drafts.length; i++) {
    if (drafts[i].end == null) {
      if (i + 1 < drafts.length && drafts[i + 1].start > drafts[i].start) {
        drafts[i].end = drafts[i + 1].start - 1;
      } else {
        drafts[i].end = drafts[i].start + 24;
      }
    }
  }

  final ts = DateTime.now().millisecondsSinceEpoch;
  return List.generate(drafts.length, (i) {
    final d = drafts[i];
    final s = math.max(1, d.start);
    final e = math.max(s, d.end ?? s);
    return Chapter(id: 'ch_${ts}_$i', title: d.title, startPage: s, endPage: e);
  });
}

String extractPrintablePdfText(Uint8List bytes) {
  final raw = latin1.decode(bytes, allowInvalid: true);
  final out = <String>[];
  final tjRe = RegExp(r'\(([^()]{2,200})\)\s*Tj');
  for (final m in tjRe.allMatches(raw)) {
    final s = m.group(1)!
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(RegExp(r'[^\x20-\x7E\u0980-\u09FF]'), ' ')
        .trim();
    if (s.length >= 2) out.add(s);
  }
  return out.join('\n');
}

BuiltSchedule buildSchedule(StudyPlan plan) {
  final cat = resolveCategory(plan);
  final pri = plan.priority;
  final minPerPage = cat.minPerPage * pri.factor;

  final valid = plan.chapters
      .where((c) => c.title.trim().isNotEmpty && c.endPage >= c.startPage)
      .toList();

  final totalPages = valid.fold<int>(0, (s, c) => s + c.pages);
  final totalMinNeeded = (totalPages * minPerPage).round();
  final hoursPerDay = plan.hoursPerDay.clamp(0.5, 16.0);
  final targetDays = plan.targetDays.clamp(1, 365);
  final budgetMin = hoursPerDay * 60.0;

  final startLocal = DateTime(plan.startDate.year, plan.startDate.month, plan.startDate.day);
  final days = List.generate(
    targetDays,
    (i) => DaySchedule(
      dayNum: i + 1,
      date: startLocal.add(Duration(days: i)),
      tasks: [],
    ),
  );

  if (valid.isNotEmpty && targetDays > 0) {
    var chIdx = 0;
    var cursor = valid[0].startPage;
    final partsMap = List.generate(valid.length, (_) => <DayTask>[]);

    for (var d = 0; d < targetDays && chIdx < valid.length; d++) {
      final isLast = d == targetDays - 1;
      final remainDays = targetDays - d;
      var remainPages = 0;
      for (var k = chIdx; k < valid.length; k++) {
        remainPages += k == chIdx ? (valid[k].endPage - cursor + 1) : valid[k].pages;
      }
      final quota = isLast ? remainPages : math.max(1, (remainPages / remainDays).round());
      var assigned = 0;

      while (chIdx < valid.length && (isLast || assigned < quota)) {
        final ch = valid[chIdx];
        final left = ch.endPage - cursor + 1;
        final take = isLast ? left : math.min(left, quota - assigned);
        final sliceEnd = cursor + take - 1;
        final task = DayTask(
          chapterId: ch.id,
          chapterTitle: ch.title,
          startPage: cursor,
          endPage: sliceEnd,
          pages: take,
          minutes: math.max(5, (take * minPerPage).round()),
          taskKey: 'd${d + 1}_${ch.id}_${cursor}_$sliceEnd',
        );
        days[d].tasks.add(task);
        partsMap[chIdx].add(task);
        assigned += take;
        cursor = sliceEnd + 1;
        if (cursor > ch.endPage) {
          chIdx++;
          if (chIdx < valid.length) cursor = valid[chIdx].startPage;
        }
      }
    }

    for (final list in partsMap) {
      if (list.length > 1) {
        for (var i = 0; i < list.length; i++) {
          list[i].partLabel = 'পর্ব ${i + 1}/${list.length}';
        }
      }
    }
  }

  final avgPages = targetDays > 0 ? totalPages / targetDays : 0.0;
  final avgMin = targetDays > 0 ? totalMinNeeded / targetDays : 0.0;
  final suggestedDays = math.max(1, (totalMinNeeded / budgetMin).ceil());
  final isTight = totalPages > 0 && avgMin > budgetMin * 1.15;

  return BuiltSchedule(
    category: cat,
    priority: pri,
    totalPages: totalPages,
    totalMinutesNeeded: totalMinNeeded,
    avgPagesPerDay: avgPages,
    avgMinutesPerDay: avgMin,
    suggestedDays: suggestedDays,
    isTight: isTight,
    endDate: days.isNotEmpty ? days.last.date : startLocal,
    days: days,
  );
}

String buildShareText(StudyPlan plan, BuiltSchedule schedule) {
  final sb = StringBuffer()
    ..writeln('📚 ${plan.bookTitle.isEmpty ? "StudyPace Routine" : plan.bookTitle}')
    ..writeln('${schedule.category.icon} ${schedule.category.label} · ${schedule.priority.label}')
    ..writeln('মোট ${schedule.totalPages} পৃষ্ঠা · ${plan.targetDays} দিন · দৈনিক ${plan.hoursPerDay} ঘ.')
    ..writeln();

  for (final d in schedule.days) {
    if (d.tasks.isEmpty) continue;
    sb.writeln('দিন ${d.dayNum} (${formatDateBn(d.date)}) — ${d.pages} পৃষ্ঠা (${formatDurationBn(d.minutes)})');
    for (final t in d.tasks) {
      final done = plan.completedKeys.contains(t.taskKey) ? 'x' : ' ';
      final part = t.partLabel != null ? ' (${t.partLabel})' : '';
      sb.writeln('  [$done] ${t.chapterTitle}$part — পৃ. ${t.startPage}-${t.endPage}');
    }
  }
  return sb.toString().trim();
}

class _DraftChapter {
  _DraftChapter(this.title, this.start, this.end);
  final String title;
  final int start;
  int? end;
}

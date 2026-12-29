import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import '../models/study_models.dart';

const _bnDigits = {'০': '0', '১': '1', '২': '2', '৩': '3', '৪': '4', '৫': '5', '৬': '6', '৭': '7', '৮': '8', '৯': '9'};
const _weekdaysBn = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহঃ', 'শুক্র', 'শনি', 'রবি'];
const _weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthsBn = ['জানু', 'ফেব্রু', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টে', 'অক্টো', 'নভে', 'ডিসে'];
const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String bnToEnDigits(String input) {
  final sb = StringBuffer();
  for (final ch in input.split('')) {
    sb.write(_bnDigits[ch] ?? ch);
  }
  return sb.toString();
}

String formatDate(DateTime dt, String lang) => lang == 'bn'
    ? '${dt.day} ${_monthsBn[dt.month - 1]}, ${_weekdaysBn[dt.weekday - 1]}'
    : '${dt.day} ${_monthsEn[dt.month - 1]}, ${_weekdaysEn[dt.weekday - 1]}';

String formatDuration(int minutes, String lang) {
  final m = math.max(0, minutes);
  final h = m ~/ 60;
  final r = m % 60;
  if (lang == 'bn') {
    if (h == 0) return '$r মি.';
    if (r == 0) return '$h ঘ.';
    return '$h ঘ. $r মি.';
  }
  if (h == 0) return '${r}m';
  if (r == 0) return '${h}h';
  return '${h}h ${r}m';
}

String formatClock(int totalMin) {
  final norm = ((totalMin % 1440) + 1440) % 1440;
  var h = norm ~/ 60;
  final m = norm % 60;
  final ap = h >= 12 ? 'PM' : 'AM';
  h = h % 12;
  if (h == 0) h = 12;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} $ap';
}

List<TimeBlock> buildTimeBlocks(int totalMinutes, {int startHour = 7, int startMinute = 0}) {
  if (totalMinutes <= 0) return [];
  var cursor = startHour * 60 + startMinute;
  var remain = totalMinutes;
  final blocks = <TimeBlock>[];
  while (remain > 0 && blocks.length < 10) {
    final dur = remain <= 60 ? remain : 50;
    blocks.add(TimeBlock(
      isBreak: false,
      minutes: dur,
      start: formatClock(cursor),
      end: formatClock(cursor + dur),
    ));
    cursor += dur;
    remain -= dur;
    if (remain > 0) {
      blocks.add(TimeBlock(isBreak: true, minutes: 10));
      cursor += 10;
    }
  }
  return blocks;
}

String _cleanTitle(String raw) => raw
    .replaceAll(RegExp(r'[.\u00B7•_]{2,}'), ' ')
    .replaceAll(RegExp(r'[\s\-–—:,|(]+$'), '')
    .replaceAll(RegExp(r'\s{2,}'), ' ')
    .trim();

StudyCategory detectCategory(String title, List<Chapter> chapters) {
  final combined = '$title ${chapters.map((c) => c.title).join(' ')}'.toLowerCase();
  if (combined.trim().isEmpty) return StudyCategory.general;
  var best = StudyCategory.general;
  var bestScore = 0;
  for (final cat in StudyCategory.values) {
    if (cat == StudyCategory.general) continue;
    var score = 0;
    for (final kw in cat.keywords) {
      if (combined.contains(kw)) score += kw.length >= 6 ? 2 : 1;
    }
    if (score > bestScore) {
      bestScore = score;
      best = cat;
    }
  }
  return best;
}

StudyCategory resolveCategory(StudyPlan plan) =>
    plan.categoryOverride != 'auto' ? StudyCategory.fromId(plan.categoryOverride) : detectCategory(plan.bookTitle, plan.chapters);

List<Chapter> parseSyllabusText(String raw) {
  final lines = bnToEnDigits(raw).split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final skipRe = RegExp(r'^(table of contents|contents|index|syllabus|সূচিপত্র|বিষয়বস্তু)[\s:–—-]*$', caseSensitive: false);
  final rangeRe = RegExp(r'^(.*?)(?:[\s.\-–—:|(]+(?:pp?\.?|pg\.?|page|pages|পৃষ্ঠা|পৃ\.?)?\s*)(\d{1,4})\s*(?:[-–—~]|to|থেকে)\s*(\d{1,4})\s*\)?\.?$', caseSensitive: false);
  final singleRe = RegExp(r'^(.*?)(?:[\s.·•_\-–—:|(]+(?:p\.?|pg\.?|page|পৃষ্ঠা|পৃ\.?)?\s*)(\d{1,4})\s*\)?$', caseSensitive: false);

  final drafts = <(String, int, int?)>[];
  for (final line in lines) {
    if (skipRe.hasMatch(line)) continue;
    final rm = rangeRe.firstMatch(line);
    if (rm != null && rm.group(1)!.trim().length >= 2) {
      final s = int.parse(rm.group(2)!);
      final e = int.parse(rm.group(3)!);
      if (s > 0 && e >= s && e <= 5000) {
        drafts.add((_cleanTitle(rm.group(1)!), s, e));
        continue;
      }
    }
    final sm = singleRe.firstMatch(line);
    if (sm != null && sm.group(1)!.trim().length >= 2) {
      final s = int.parse(sm.group(2)!);
      if (s > 0 && s <= 5000) drafts.add((_cleanTitle(sm.group(1)!), s, null));
    }
  }

  final resolved = <Chapter>[];
  final ts = DateTime.now().millisecondsSinceEpoch;
  for (var i = 0; i < drafts.length; i++) {
    final (title, s, rawE) = drafts[i];
    final e = rawE ?? (i + 1 < drafts.length && drafts[i + 1].$2 > s ? drafts[i + 1].$2 - 1 : s + 20);
    resolved.add(Chapter(id: 'ch_${ts}_$i', title: title, startPage: math.max(1, s), endPage: math.max(s, e)));
  }
  return resolved;
}

String extractPrintablePdfText(Uint8List bytes) {
  final raw = latin1.decode(bytes, allowInvalid: true);
  final out = <String>[];
  for (final m in RegExp(r'\(([^()]{2,200})\)\s*Tj').allMatches(raw)) {
    final s = m.group(1)!.replaceAll(RegExp(r'[^\x20-\x7E\u0980-\u09FF]'), ' ').trim();
    if (s.length >= 2) out.add(s);
  }
  return out.join('\n');
}

BuiltSchedule buildSchedule(StudyPlan plan, {int startHour = 7, int startMinute = 0}) {
  final cat = resolveCategory(plan);
  final pri = plan.priority;
  final minPerPage = cat.minPerPage * pri.factor;
  final valid = plan.chapters.where((c) => c.title.trim().isNotEmpty && c.endPage >= c.startPage).toList();
  final totalPages = valid.fold<int>(0, (s, c) => s + c.pages);
  final targetDays = plan.targetDays.clamp(1, 365);
  final startLocal = DateTime(plan.startDate.year, plan.startDate.month, plan.startDate.day);

  final dayTasks = List.generate(targetDays, (_) => <DayTask>[]);
  if (valid.isNotEmpty) {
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
        dayTasks[d].add(task);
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
          list[i].partNum = i + 1;
          list[i].partTotal = list.length;
        }
      }
    }
  }

  final days = List.generate(targetDays, (i) {
    final tasks = dayTasks[i];
    final mins = tasks.fold<int>(0, (s, t) => s + t.minutes);
    return DaySchedule(
      dayNum: i + 1,
      date: startLocal.add(Duration(days: i)),
      tasks: tasks,
      sessions: buildTimeBlocks(mins, startHour: startHour, startMinute: startMinute),
    );
  });

  return BuiltSchedule(category: cat, priority: pri, totalPages: totalPages, days: days);
}

String buildShareText(StudyPlan plan, BuiltSchedule schedule, String lang) {
  final sb = StringBuffer()
    ..writeln(plan.bookTitle.isEmpty ? 'StudyPace Routine' : plan.bookTitle)
    ..writeln('${schedule.category.icon} ${schedule.category.label(lang)} · ${schedule.totalPages} ${lang == 'bn' ? 'পৃ.' : 'pgs'}');

  for (final d in schedule.days) {
    if (d.tasks.isEmpty) continue;
    final times = d.sessions.where((b) => !b.isBreak).map((b) => '${b.start}-${b.end}').join(', ');
    sb.writeln('\n${lang == 'bn' ? 'দিন' : 'Day'} ${d.dayNum} (${formatDate(d.date, lang)}) [$times]');
    for (final t in d.tasks) {
      final done = plan.completedKeys.contains(t.taskKey) ? 'x' : ' ';
      sb.writeln('  [$done] ${t.chapterTitle} (p.${t.startPage}-${t.endPage})');
    }
  }
  return sb.toString().trim();
}

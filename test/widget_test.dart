import 'package:flutter_test/flutter_test.dart';
import 'package:studypace/logic/syllabus_parser.dart';
import 'package:studypace/models/study_models.dart';

void main() {
  test('converts Bengali digits to English digits', () {
    expect(bnToEnDigits('০১২৩৪৫৬৭৮৯'), '0123456789');
  });

  test('parses mixed Bengali and English TOC lines', () {
    const sample = '''
সূচিপত্র
অধ্যায় ১: মুঘল সাম্রাজ্য ... ১-৩০
অধ্যায় ২: ব্রিটিশ বিস্তার — পৃ. 31-75
Chapter 3: Revolt of 1857 (pp. 76-120)
Chapter 4: Reform Movements ... 121
''';
    final parsed = parseSyllabusText(sample);
    expect(parsed.length, 4);
    expect(parsed[0].startPage, 1);
    expect(parsed[0].endPage, 30);
    expect(parsed[3].startPage, 121);
    expect(parsed[3].endPage, greaterThanOrEqualTo(121));
  });

  test('auto-detects categories accurately', () {
    expect(detectCategory('Modern Indian History', [Chapter(id: '1', title: 'Revolt of 1857', startPage: 1, endPage: 10)]), StudyCategory.history);
    expect(detectCategory('ভারতের ভূগোল', [Chapter(id: '1', title: 'নদ-নদী ও জলবায়ু', startPage: 1, endPage: 10)]), StudyCategory.geography);
    expect(detectCategory('Physics Paper 1', [Chapter(id: '1', title: 'Vectors & Gravitation', startPage: 1, endPage: 10)]), StudyCategory.science);
    expect(detectCategory('Calculus', [Chapter(id: '1', title: 'Matrix and Integral', startPage: 1, endPage: 10)]), StudyCategory.math);
    expect(detectCategory('DSA Handbook', [Chapter(id: '1', title: 'Graphs & Dynamic Programming', startPage: 1, endPage: 10)]), StudyCategory.cs);
  });

  test('buildSchedule conserves every page without gaps or overlaps', () {
    final plan = createSamplePlan('history');
    final schedule = buildSchedule(plan);
    final tasks = schedule.days.expand((d) => d.tasks).toList();
    final sumPages = tasks.fold<int>(0, (s, t) => s + t.pages);
    expect(sumPages, schedule.totalPages);
    expect(schedule.category, StudyCategory.history);

    for (final ch in plan.chapters) {
      final slices = tasks.where((t) => t.chapterId == ch.id).toList();
      expect(slices.first.startPage, ch.startPage);
      expect(slices.last.endPage, ch.endPage);
      for (var i = 1; i < slices.length; i++) {
        expect(slices[i].startPage, slices[i - 1].endPage + 1);
      }
    }
  });
}

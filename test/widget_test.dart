import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:studypace/logic/pdf_exporter.dart';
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
Chapter 2: British Expansion — pp. 31-80
Chapter 3: Revolt of 1857 ... 81
''';
    final parsed = parseSyllabusText(sample);
    expect(parsed.length, 3);
    expect(parsed[0].startPage, 1);
    expect(parsed[0].endPage, 30);
    expect(parsed[2].startPage, 81);
    expect(parsed[2].endPage, greaterThanOrEqualTo(81));
  });

  test('auto-detects subject categories accurately', () {
    expect(detectCategory('Modern Indian History', [Chapter(id: '1', title: 'Revolt of 1857', startPage: 1, endPage: 10)]), StudyCategory.history);
    expect(detectCategory('ভারতের ভূগোল', [Chapter(id: '1', title: 'নদ-নদী ও জলবায়ু', startPage: 1, endPage: 10)]), StudyCategory.geography);
    expect(detectCategory('Physics', [Chapter(id: '1', title: 'Vectors & Force', startPage: 1, endPage: 10)]), StudyCategory.science);
  });

  test('buildSchedule conserves pages and generates clock timings', () {
    final plan = StudyPlan(
      id: 'p1',
      bookTitle: 'Modern History',
      targetDays: 10,
      hoursPerDay: 2,
      chapters: [
        Chapter(id: 'c1', title: 'Mughal Empire', startPage: 1, endPage: 60),
        Chapter(id: 'c2', title: 'British Expansion', startPage: 61, endPage: 120),
      ],
    );
    final schedule = buildSchedule(plan, startHour: 7, startMinute: 0);
    final tasks = schedule.days.expand((d) => d.tasks).toList();
    expect(tasks.fold<int>(0, (s, t) => s + t.pages), 120);
    expect(schedule.days.first.sessions.isNotEmpty, isTrue);
    expect(schedule.days.first.sessions.first.start, '07:00 AM');
  });

  test('buildRoutinePdfBytes generates valid PDF with Bengali + English text', () async {
    final plan = StudyPlan(
      id: 'p2',
      bookTitle: 'আধুনিক ভারতের ইতিহাস / History',
      targetDays: 5,
      hoursPerDay: 2,
      chapters: [
        Chapter(id: 'c1', title: 'অধ্যায় ১: মুঘল সাম্রাজ্য', startPage: 1, endPage: 30),
        Chapter(id: 'c2', title: 'Chapter 2: British Expansion', startPage: 31, endPage: 60),
      ],
    );
    final schedule = buildSchedule(plan, startHour: 7, startMinute: 0);
    final rawFont = await File('assets/fonts/NotoSansBengali-Regular.ttf').readAsBytes();
    final pdfBytes = await buildRoutinePdfBytes(
      plan: plan,
      schedule: schedule,
      lang: 'bn',
      customFontData: ByteData.sublistView(rawFont),
    );
    expect(pdfBytes.length, greaterThan(1000));
    expect(String.fromCharCodes(pdfBytes.sublist(0, 4)), '%PDF');
  });
}
